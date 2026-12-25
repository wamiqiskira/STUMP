import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_empty_state.dart';
import '../../../core/widgets/offline_status_banner.dart';
import '../../../shared/themes/app_colors.dart';

/// Measurement & clinical template library — full engine arrives in Phase 4.
class TemplatesScreen extends StatelessWidget {
  const TemplatesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool isWide = MediaQuery.sizeOf(context).width >= 840;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Templates'),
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
                children: <Widget>[
                  ClinicalCard(
                    borderColor: AppColors.statusWarning.withValues(alpha: 0.4),
                    backgroundColor: AppColors.statusWarning.withValues(
                      alpha: 0.06,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Icon(
                          Icons.verified_user_outlined,
                          color: AppColors.statusWarning,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Clinical review governance',
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Starter measurement protocols are always '
                                'marked DRAFT until reviewed by a qualified '
                                'Prosthetics & Orthotics professional.',
                                style: theme.textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const ClinicalCard(
                    child: ClinicalEmptyState(
                      icon: Icons.straighten_outlined,
                      badgeText: 'Phase 4 module',
                      title: 'Versioned template engine',
                      message:
                          'The `measurement_templates`, `template_versions`, and '
                          '`template_measurements` tables are ready in SQLite. '
                          'The 25 starter P&O templates, bilateral workflow, and '
                          'administrative template editor arrive in Phase 4.',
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
