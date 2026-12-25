import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants/app_constants.dart';
import '../core/services/app_providers.dart';
import '../core/services/connectivity_service.dart';
import '../features/authentication/domain/auth_models.dart';
import '../features/authentication/presentation/auth_providers.dart';
import '../shared/themes/app_theme.dart';
import '../shared/themes/theme_provider.dart';
import 'router.dart';

/// Root Material 3 application widget with automatic foreground sync trigger.
class PoClinicalStudioApp extends ConsumerStatefulWidget {
  const PoClinicalStudioApp({super.key});

  @override
  ConsumerState<PoClinicalStudioApp> createState() =>
      _PoClinicalStudioAppState();
}

class _PoClinicalStudioAppState extends ConsumerState<PoClinicalStudioApp> {
  AppLifecycleListener? _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(onResume: _triggerBackgroundSync);
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    super.dispose();
  }

  void _triggerBackgroundSync() {
    final env = ref.read(environmentConfigProvider);
    if (!env.hasCloudBackend) return;
    final ConnectivityStatus conn =
        ref.read(connectivityStatusProvider).valueOrNull ??
        ConnectivityStatus.offline;
    if (conn == ConnectivityStatus.offline) return;
    final AuthSession? session = ref.read(authSessionProvider).valueOrNull;
    unawaited(
      ref
          .read(syncEngineProvider)
          .syncNow(
            conn,
            clinicId: session?.clinicId,
            accessToken: session?.accessToken,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeMode themeMode = ref.watch(themeModeProvider);
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
