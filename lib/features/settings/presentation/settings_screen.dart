import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/connectivity_service.dart';
import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/offline_status_banner.dart';
import '../../../database/daos/dashboard_dao.dart';
import '../../../database/database_provider.dart';
import '../../../shared/themes/app_typography.dart';
import '../../../shared/themes/theme_provider.dart';
import '../../ai_assistant/data/siwc_auth_service.dart';
import '../../ai_assistant/presentation/ai_providers.dart';
import '../../authentication/domain/auth_models.dart';
import '../../authentication/presentation/auth_providers.dart';

final FutureProvider<int> _databaseTableCountProvider = FutureProvider<int>((
  Ref ref,
) {
  return ref.watch(appDatabaseProvider).dashboardDao.countTables();
});

/// Settings & offline diagnostics screen.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final ThemeMode themeMode = ref.watch(themeModeProvider);
    final envConfig = ref.watch(environmentConfigProvider);
    final ConnectivityStatus connectivity =
        ref.watch(connectivityStatusProvider).valueOrNull ??
        ConnectivityStatus.offline;
    final SyncSummary syncSummary =
        ref.watch(syncSummaryProvider).valueOrNull ?? SyncSummary.empty;
    final AsyncValue<int> tableCountAsync = ref.watch(
      _databaseTableCountProvider,
    );
    final AuthSession? session = ref.watch(authSessionProvider).valueOrNull;
    final SiwcSession? siwcSession = ref.watch(siwcSessionProvider).valueOrNull;
    final bool isWide = MediaQuery.sizeOf(context).width >= 840;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        actions: const <Widget>[
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: OfflineStatusBanner(),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isWide ? 24 : 16,
            vertical: 16,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  ClinicalCard(
                    onTap: () => context.go('/settings/account'),
                    child: Row(
                      children: <Widget>[
                        CircleAvatar(
                          backgroundColor: theme.colorScheme.primaryContainer,
                          foregroundColor: theme.colorScheme.primary,
                          child: const Icon(Icons.verified_user_outlined),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Account & Cloud Access',
                                style: theme.textTheme.titleMedium,
                              ),
                              Text(
                                session == null
                                    ? 'Sign in for cloud sync & RLS role enforcement'
                                    : '${session.fullName} • ${session.role.label}${session.isOfflineLocalMode ? ' (local)' : ''}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  ClinicalCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('Appearance', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 6),
                        Text(
                          'Choose a light clinical surface or a low-glare dark workspace.',
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: SegmentedButton<ThemeMode>(
                            segments: const <ButtonSegment<ThemeMode>>[
                              ButtonSegment<ThemeMode>(
                                value: ThemeMode.system,
                                icon: Icon(Icons.brightness_auto_outlined),
                                label: Text('System'),
                              ),
                              ButtonSegment<ThemeMode>(
                                value: ThemeMode.light,
                                icon: Icon(Icons.light_mode_outlined),
                                label: Text('Light'),
                              ),
                              ButtonSegment<ThemeMode>(
                                value: ThemeMode.dark,
                                icon: Icon(Icons.dark_mode_outlined),
                                label: Text('Dark'),
                              ),
                            ],
                            selected: <ThemeMode>{themeMode},
                            onSelectionChanged: (Set<ThemeMode> selection) {
                              ref
                                  .read(themeModeProvider.notifier)
                                  .setThemeMode(selection.first);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  ClinicalCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Offline database & sync diagnostics',
                          style: theme.textTheme.titleMedium,
                        ),
                        const Divider(height: 20),
                        _DiagRow(
                          label: 'Local SQLite tables',
                          value: tableCountAsync.when(
                            loading: () => 'Checking...',
                            error: (e, _) => 'Error',
                            data:
                                (int count) =>
                                    '$count / ${AppConstants.expectedSchemaTableCount}',
                          ),
                        ),
                        _DiagRow(
                          label: 'Connectivity',
                          value:
                              connectivity == ConnectivityStatus.online
                                  ? 'Online'
                                  : 'Offline',
                        ),
                        _DiagRow(
                          label: 'Pending sync operations',
                          value: '${syncSummary.pendingCount}',
                        ),
                        _DiagRow(
                          label: 'Failed sync operations',
                          value: '${syncSummary.failedCount}',
                        ),
                        _DiagRow(
                          label: 'Cloud backend',
                          value:
                              envConfig.hasCloudBackend
                                  ? 'Configured'
                                  : 'Local-only (offline mode)',
                        ),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton.icon(
                            onPressed: () => context.go('/settings/sync'),
                            icon: const Icon(Icons.sync_rounded, size: 18),
                            label: const Text('Open Sync Center'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  ClinicalCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Application & licensing',
                          style: theme.textTheme.titleMedium,
                        ),
                        const Divider(height: 20),
                        const _DiagRow(
                          label: 'Application',
                          value: AppConstants.appName,
                        ),
                        const _DiagRow(
                          label: 'Version',
                          value: AppConstants.appVersion,
                        ),
                        _DiagRow(
                          label: 'Environment',
                          value: envConfig.environment.label,
                        ),
                        const _DiagRow(
                          label: 'Open-source license',
                          value: AppConstants.licenseName,
                        ),
                        _DiagRow(
                          label: 'AI provider',
                          value:
                              siwcSession != null &&
                                      siwcSession.hasTokenSharingScope
                                  ? 'ChatGPT SIWC (${siwcSession.email ?? 'connected'})'
                                  : 'Open-source SIWC (dynamic registration, not connected)',
                        ),
                        const _DiagRow(
                          label: 'Embedded AI secrets',
                          value: 'None (OAuth PKCE token sharing)',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DiagRow extends StatelessWidget {
  const _DiagRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w500,
                fontFeatures: AppTypography.tabularFigures,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
