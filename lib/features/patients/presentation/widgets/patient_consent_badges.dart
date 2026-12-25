import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/clinical_constants.dart';
import '../../../../database/database.dart';
import '../../../../shared/themes/app_colors.dart';

/// Compact pill indicators showing granular consent status.
class PatientConsentBadges extends StatelessWidget {
  const PatientConsentBadges({super.key, required this.consents});

  final List<PatientConsent> consents;

  bool _isGranted(ConsentType type) {
    for (final PatientConsent c in consents) {
      if (c.consentType == type.value) {
        return c.granted && c.revokedAt == null;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: <Widget>[
        _ConsentPill(
          label: 'Data',
          granted: _isGranted(ConsentType.dataProcessing),
        ),
        _ConsentPill(
          label: 'Photo',
          granted: _isGranted(ConsentType.photography),
        ),
        _ConsentPill(
          label: 'AI',
          granted: _isGranted(ConsentType.aiProcessing),
        ),
      ],
    );
  }
}

class _ConsentPill extends StatelessWidget {
  const _ConsentPill({required this.label, required this.granted});

  final String label;
  final bool granted;

  @override
  Widget build(BuildContext context) {
    final Color color =
        granted ? AppColors.statusSuccess : AppColors.statusWarning;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            granted
                ? Icons.check_circle_outline_rounded
                : Icons.remove_circle_outline_rounded,
            size: 13,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            '$label: ${granted ? 'Granted' : 'Not granted'}',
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
