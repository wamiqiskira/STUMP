import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/clinical_constants.dart';
import '../../../../core/utilities/age_calculator.dart';
import '../../../../core/widgets/clinical_card.dart';
import '../../../../database/daos/patients_dao.dart';
import '../../../../database/database.dart';
import '../../../../shared/themes/app_colors.dart';
import '../../../../shared/themes/app_typography.dart';

/// Directory summary card representing one offline patient record.
class PatientListCard extends StatelessWidget {
  const PatientListCard({super.key, required this.item, required this.onTap});

  final PatientListItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Patient p = item.patient;
    final String? ageLabel = AgeCalculator.calculate(p.dateOfBirth);
    final String? sexLabel = PatientSex.fromValue(p.sex)?.label;

    final List<String> metaParts = <String>[
      if (ageLabel != null) ageLabel,
      if (sexLabel != null && sexLabel != 'Prefer not to state') sexLabel,
      if (p.mobileNumber != null && p.mobileNumber!.trim().isNotEmpty)
        p.mobileNumber!.trim(),
    ];

    return ClinicalCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          CircleAvatar(
            radius: 22,
            backgroundColor: theme.colorScheme.primaryContainer,
            foregroundColor: theme.colorScheme.primary,
            child: Text(
              p.fullName.trim().isNotEmpty
                  ? p.fullName.trim()[0].toUpperCase()
                  : '?',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        p.fullName,
                        style: theme.textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        p.patientNumber,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          fontFeatures: AppTypography.tabularFigures,
                        ),
                      ),
                    ),
                  ],
                ),
                if (metaParts.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    metaParts.join('  •  '),
                    style: theme.textTheme.bodyMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    _StatusTag(
                      icon: Icons.assignment_outlined,
                      label:
                          item.activeCaseCount > 0
                              ? '${item.activeCaseCount} active case${item.activeCaseCount == 1 ? '' : 's'}'
                              : item.totalCaseCount > 0
                              ? '${item.totalCaseCount} closed'
                              : 'No cases',
                      color:
                          item.activeCaseCount > 0
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                    ),
                    if (item.hasAllergies)
                      const _StatusTag(
                        icon: Icons.warning_amber_rounded,
                        label: 'Allergies noted',
                        color: AppColors.statusDanger,
                      ),
                    if (!item.hasDataConsent)
                      const _StatusTag(
                        icon: Icons.privacy_tip_outlined,
                        label: 'Consent pending',
                        color: AppColors.statusWarning,
                      ),
                    if (item.isIncomplete)
                      const _StatusTag(
                        icon: Icons.edit_note_rounded,
                        label: 'Incomplete',
                        color: AppColors.statusInfo,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            Icons.chevron_right_rounded,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

class _StatusTag extends StatelessWidget {
  const _StatusTag({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
