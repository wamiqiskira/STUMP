/// Configurable interview question protocols aligned with Parts 12.3–12.5.
///
/// Marked as configurable drafts pending review by qualified P&O professionals.
class AiInterviewProtocol {
  const AiInterviewProtocol({
    required this.id,
    required this.title,
    required this.questions,
    this.isDraftProtocol = true,
  });

  final String id;
  final String title;
  final List<String> questions;
  final bool isDraftProtocol;
}

class AiInterviewProtocols {
  AiInterviewProtocols._();

  static const List<String> prostheticCore = <String>[
    'Cause of amputation',
    'Date of amputation',
    'Amputation level and side',
    'Surgical history & wound healing',
    'Residual limb skin condition & bony prominences',
    'Pain & phantom limb sensations',
    'Previous prosthesis, socket, suspension, and component history',
    'Functional mobility, walking aids, and fall history',
    'Occupational demands and patient expectations',
  ];

  static const List<String> orthoticCore = <String>[
    'Chief complaint, onset, duration, and progression',
    'Pain characteristics',
    'Previous treatment and previous orthoses',
    'Medical & surgical history',
    'Neurological symptoms, muscle weakness, spasticity',
    'Deformity and joint stiffness',
    'Balance, gait, and functional limitations',
    'Patient goals',
  ];

  static const Map<String, List<String>> deviceSpecificExtras =
      <String, List<String>>{
        'afo': <String>[
          'Foot drop history',
          'Toe clearance challenges',
          'Recent falls',
          'Ankle control needs',
          'Previous AFO experience',
        ],
        'kafo': <String>[
          'Knee instability or buckling',
          'Recurvatum episodes',
          'Standing ability',
          'Walking aids used',
        ],
        'bk': <String>[
          'Residual limb issues',
          'Socket comfort & fit',
          'Suspension reliability',
          'Daily prosthetic wearing time',
        ],
        'ak': <String>[
          'Socket comfort & ischial/brim tolerance',
          'Hip control',
          'Knee stability',
          'Walking terrain & endurance',
        ],
        'crow': <String>[
          'Diabetes-related foot history',
          'Previous ulceration or Charcot history',
          'Offloading history',
          'Skin monitoring routine',
        ],
      };

  static AiInterviewProtocol forCase({
    required String domain,
    String? deviceSnapshot,
  }) {
    final List<String> questions = <String>[
      ...(domain == 'prosthetics' ? prostheticCore : orthoticCore),
    ];
    final String normalized = (deviceSnapshot ?? '').toLowerCase();
    for (final MapEntry<String, List<String>> entry
        in deviceSpecificExtras.entries) {
      if (normalized.contains(entry.key) ||
          (entry.key == 'bk' && normalized.contains('transtibial')) ||
          (entry.key == 'ak' && normalized.contains('transfemoral'))) {
        questions.addAll(entry.value);
      }
    }
    return AiInterviewProtocol(
      id: 'protocol-$domain-${normalized.isEmpty ? 'general' : normalized}',
      title:
          domain == 'prosthetics'
              ? 'Prosthetic History Protocol (DRAFT configurable)'
              : 'Orthotic History Protocol (DRAFT configurable)',
      questions: questions,
    );
  }
}
