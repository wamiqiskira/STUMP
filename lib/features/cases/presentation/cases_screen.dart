import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_empty_state.dart';
import '../../../core/widgets/offline_status_banner.dart';

/// Clinical cases & device jobs workspace — full workflow arrives in Phase 3.
class CasesScreen extends StatelessWidget {
  const CasesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final bool isWide = MediaQuery.sizeOf(context).width >= 840;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cases'),
        actions: const <Widget>[
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: OfflineStatusBanner(),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isWide ? 24 : 16,
            vertical: 16,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: const ClinicalCard(
                child: ClinicalEmptyState(
                  icon: Icons.assignment_outlined,
                  badgeText: 'Phase 3 module',
                  title: 'Cases & device classification',
                  message:
                      'The `cases`, `device_categories`, `devices`, and `visits` '
                      'tables are active in SQLite. Job number generation '
                      '(`PO-YYYY-NNNNNN-NN`), Prosthetics/Orthotics hierarchy, '
                      'laterality, and the 12-stage status workflow arrive in Phase 3.',
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
