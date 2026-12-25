/// Structured clinical examination dropdown presets covering every category
/// in General, Prosthetic, and Orthotic assessments (Part 11).
class ExaminationDropdownOption {
  const ExaminationDropdownOption({
    required this.key,
    required this.label,
    required this.options,
  });

  final String key;
  final String label;
  final List<String> options;
}

class ExaminationDropdownOptions {
  ExaminationDropdownOptions._();

  static const List<ExaminationDropdownOption> general =
      <ExaminationDropdownOption>[
        ExaminationDropdownOption(
          key: 'skin_condition',
          label: 'Skin condition',
          options: <String>[
            'Intact / healthy',
            'Dry / flaky',
            'Redness / erythema',
            'Callus / hyperkeratosis',
            'Blister / abrasion',
            'Ulcer / open wound',
            'Rash / dermatitis',
            'Grafted / fragile',
          ],
        ),
        ExaminationDropdownOption(
          key: 'swelling',
          label: 'Swelling / oedema',
          options: <String>[
            'None',
            'Mild (+1)',
            'Moderate (+2)',
            'Severe (+3)',
            'Fluctuating / diurnal',
          ],
        ),
        ExaminationDropdownOption(
          key: 'pain',
          label: 'Pain level',
          options: <String>[
            'No pain (0/10)',
            'Mild (1-3/10)',
            'Moderate (4-6/10)',
            'Severe (7-10/10)',
            'Pressure-induced',
            'Phantom limb pain',
          ],
        ),
        ExaminationDropdownOption(
          key: 'range_of_motion',
          label: 'Range of motion',
          options: <String>[
            'Full / normal',
            'Mildly restricted',
            'Moderately restricted',
            'Severely restricted',
            'Hypermobile',
            'Contracture present',
          ],
        ),
        ExaminationDropdownOption(
          key: 'muscle_strength',
          label: 'Muscle strength (MMT)',
          options: <String>[
            'Grade 5 (Normal)',
            'Grade 4 (Good)',
            'Grade 3 (Fair)',
            'Grade 2 (Poor)',
            'Grade 1 (Trace)',
            'Grade 0 (Zero)',
          ],
        ),
        ExaminationDropdownOption(
          key: 'sensation',
          label: 'Sensation',
          options: <String>[
            'Intact',
            'Diminished / impaired',
            'Absent / anaesthetic',
            'Hypersensitive / allodynia',
            'Paraesthesia / tingling',
          ],
        ),
        ExaminationDropdownOption(
          key: 'joint_stability',
          label: 'Joint stability',
          options: <String>[
            'Stable',
            'Mild laxity',
            'Medial-lateral instability',
            'AP / hyperextension instability',
            'Unstable / buckling',
          ],
        ),
        ExaminationDropdownOption(
          key: 'deformity',
          label: 'Deformity',
          options: <String>[
            'None noted',
            'Mild',
            'Moderate',
            'Severe',
            'Varus',
            'Valgus',
            'Equinus / flexion',
          ],
        ),
        ExaminationDropdownOption(
          key: 'gait',
          label: 'Gait',
          options: <String>[
            'Normal / independent',
            'Antalgic / limping',
            'Uses cane / stick',
            'Uses crutches',
            'Uses walker',
            'Non-ambulatory',
          ],
        ),
        ExaminationDropdownOption(
          key: 'balance',
          label: 'Balance',
          options: <String>[
            'Good (independent)',
            'Fair (needs support)',
            'Poor (high fall risk)',
            'Sitting balance only',
          ],
        ),
        ExaminationDropdownOption(
          key: 'functional_ability',
          label: 'Functional level',
          options: <String>[
            'K0 - Non-ambulatory',
            'K1 - Household ambulator',
            'K2 - Limited community',
            'K3 - Unlimited community',
            'K4 - High activity / sport',
          ],
        ),
      ];

  static const List<ExaminationDropdownOption> prosthetic =
      <ExaminationDropdownOption>[
        ExaminationDropdownOption(
          key: 'residual_limb_length',
          label: 'Residual limb length',
          options: <String>[
            'Short',
            'Medium / ideal',
            'Long',
            'Very short',
            'Disarticulation',
          ],
        ),
        ExaminationDropdownOption(
          key: 'residual_limb_shape',
          label: 'Residual limb shape',
          options: <String>[
            'Conical',
            'Cylindrical',
            'Bulbous',
            'Flabby / redundant tissue',
            'Dog-ears present',
          ],
        ),
        ExaminationDropdownOption(
          key: 'scarring',
          label: 'Scarring',
          options: <String>[
            'Well-healed / mobile',
            'Adherent',
            'Sensitive / painful',
            'Invaginated',
            'Hypertrophic / keloid',
            'Healing / sutures present',
          ],
        ),
        ExaminationDropdownOption(
          key: 'bony_prominences',
          label: 'Bony prominences',
          options: <String>[
            'Well-padded',
            'Prominent fibular head',
            'Prominent tibial crest',
            'Prominent distal end',
            'Sharp bone / osteophyte',
            'Requires extra relief',
          ],
        ),
        ExaminationDropdownOption(
          key: 'muscle_condition',
          label: 'Muscle condition',
          options: <String>[
            'Firm / good tone',
            'Soft / flaccid',
            'Atrophied',
            'Spastic',
            'Good myoelectric signal',
          ],
        ),
        ExaminationDropdownOption(
          key: 'contractures',
          label: 'Contractures',
          options: <String>[
            'None',
            'Knee flexion < 15 deg',
            'Knee flexion >= 15 deg',
            'Hip flexion < 20 deg',
            'Hip flexion >= 20 deg',
            'Elbow / shoulder contracture',
          ],
        ),
        ExaminationDropdownOption(
          key: 'socket_tolerance',
          label: 'Socket tolerance',
          options: <String>[
            'Good / comfortable',
            'Moderate (minor pressure)',
            'Poor (painful / redness)',
            'First-time user',
          ],
        ),
        ExaminationDropdownOption(
          key: 'suspension_observations',
          label: 'Suspension preference',
          options: <String>[
            'Silicone liner + pin lock',
            'Suction / vacuum',
            'Sleeve suspension',
            'Supracondylar (PTB-SC)',
            'Pelvic belt / harness',
            'Self-suspending',
          ],
        ),
      ];

  static const List<ExaminationDropdownOption> orthotic =
      <ExaminationDropdownOption>[
        ExaminationDropdownOption(
          key: 'deformity_flexibility',
          label: 'Deformity type',
          options: <String>[
            'Flexible / reducible',
            'Semi-rigid',
            'Rigid / fixed',
            'No deformity',
          ],
        ),
        ExaminationDropdownOption(
          key: 'correctability',
          label: 'Correctability',
          options: <String>[
            'Fully correctable',
            'Partially correctable',
            'Accommodative only',
            'Not applicable',
          ],
        ),
        ExaminationDropdownOption(
          key: 'joint_alignment',
          label: 'Joint alignment',
          options: <String>[
            'Neutral',
            'Varus',
            'Valgus',
            'Equinus / plantarflexed',
            'Calcaneus / dorsiflexed',
            'Recurvatum / hyperextension',
          ],
        ),
        ExaminationDropdownOption(
          key: 'muscle_imbalance',
          label: 'Muscle imbalance',
          options: <String>[
            'None',
            'Weak dorsiflexors (foot drop)',
            'Weak plantarflexors',
            'Weak quadriceps',
            'Spastic calf / invertors',
            'Global weakness',
          ],
        ),
        ExaminationDropdownOption(
          key: 'contractures',
          label: 'Contractures',
          options: <String>[
            'None',
            'Mild Achilles tightness',
            'Fixed equinus',
            'Knee flexion contracture',
            'Hip flexion contracture',
            'Wrist / finger tightness',
          ],
        ),
        ExaminationDropdownOption(
          key: 'spasticity',
          label: 'Spasticity (MAS)',
          options: <String>[
            '0 - No increase in tone',
            '1 - Slight catch',
            '1+ - Catch & min resistance',
            '2 - Marked increase',
            '3 - Considerable / difficult',
            '4 - Rigid',
          ],
        ),
        ExaminationDropdownOption(
          key: 'weight_bearing',
          label: 'Weight-bearing',
          options: <String>[
            'Full weight-bearing',
            'Partial weight-bearing',
            'Non-weight-bearing',
            'Unstable on stance',
          ],
        ),
        ExaminationDropdownOption(
          key: 'orthotic_objectives',
          label: 'Primary objective',
          options: <String>[
            'Control / stabilize joint',
            'Assist weak motion',
            'Prevent deformity progression',
            'Offload / relieve pressure',
            'Correct flexible alignment',
            'Immobilize / protect',
          ],
        ),
      ];

  static List<ExaminationDropdownOption> forDomain(String domain) =>
      domain == 'orthotics' ? orthotic : prosthetic;
}
