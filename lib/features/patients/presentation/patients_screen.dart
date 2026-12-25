import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_empty_state.dart';
import '../../../core/widgets/offline_status_banner.dart';

/// Patients workspace foundation — full CRUD & profile arrive in Phase 2.
class PatientsScreen extends StatelessWidget {
  const PatientsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final bool isWide = MediaQuery.sizeOf(context).width >= 840;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Patients'),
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
                  icon: Icons.people_outline_rounded,
                  badgeText: 'Phase 2 module',
                  title: 'Patient registration & profiles',
                  message:
                      'The normalized `patients` and `patient_consents` SQLite '
                      'tables are initialized and ready offline. Full registration '
                      '(`PO-YYYY-NNNNNN`), search, filters, sorting, and multi-tab '
                      'patient profiles are the next implementation phase.',
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
