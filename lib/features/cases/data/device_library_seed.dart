import 'dart:convert';

/// Immutable seed definition for a configurable P&O device category.
class SeedDeviceCategory {
  const SeedDeviceCategory({
    required this.id,
    required this.domain,
    required this.anatomicalRegion,
    required this.name,
    required this.code,
    required this.sortOrder,
  });

  final String id;
  final String domain;
  final String anatomicalRegion;
  final String name;
  final String code;
  final int sortOrder;
}

/// Immutable seed definition for a configurable P&O device entry.
class SeedDevice {
  const SeedDevice({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.code,
    required this.designSchema,
    this.description,
  });

  final String id;
  final String categoryId;
  final String name;
  final String code;
  final String? description;
  final Map<String, Object?> designSchema;

  String get designAttributesSchemaJson => jsonEncode(designSchema);
}

/// Complete starter P&O device classification catalog (Part 7.1 & 7.2).
///
/// Uses deterministic IDs so `InsertMode.insertOrIgnore` is 100% idempotent.
/// Covers 11 categories and all 91 specified prosthetic and orthotic devices.
class DeviceLibrarySeed {
  DeviceLibrarySeed._();

  static const Map<String, Object?> _upperProstheticSchema = <String, Object?>{
    'fields': <Map<String, Object?>>[
      <String, Object?>{
        'key': 'socket_type',
        'label': 'Socket type',
        'options': <String>[
          'Self-suspending',
          'Muenster',
          'Northwestern',
          'Supracondylar',
          'Custom laminated',
          'Thermoplastic',
        ],
      },
      <String, Object?>{
        'key': 'suspension_type',
        'label': 'Suspension type',
        'options': <String>[
          'Anatomical',
          'Figure-of-8 harness',
          'Suction',
          'Pin lock',
          'BOA / strap',
        ],
      },
      <String, Object?>{
        'key': 'liner',
        'label': 'Liner',
        'options': <String>['None', 'Silicone', 'Gel', 'Foam', 'Urethane'],
      },
      <String, Object?>{
        'key': 'locking_mechanism',
        'label': 'Locking mechanism',
        'options': <String>[
          'None',
          'Shuttle lock',
          'Lanyard',
          'Elevated vacuum',
        ],
      },
      <String, Object?>{
        'key': 'terminal_device',
        'label': 'Terminal device',
        'options': <String>[
          'Passive cosmetic hand',
          'Split hook',
          'Voluntary opening hand',
          'Myoelectric hand',
          'Multi-articulating hand',
          'Activity-specific',
        ],
      },
      <String, Object?>{
        'key': 'control_mechanism',
        'label': 'Control mechanism',
        'options': <String>[
          'Body powered',
          'Myoelectric',
          'Hybrid',
          'Passive cosmetic',
          'Externally powered',
        ],
      },
      <String, Object?>{
        'key': 'cosmetic_covering',
        'label': 'Cosmetic covering',
        'options': <String>[
          'None',
          'Silicone glove',
          'PVC glove',
          'Custom foam cover',
        ],
      },
      <String, Object?>{
        'key': 'components',
        'label': 'Components / notes',
        'options': <String>[],
      },
    ],
  };

  static const Map<String, Object?> _lowerProstheticSchema = <String, Object?>{
    'fields': <Map<String, Object?>>[
      <String, Object?>{
        'key': 'socket_type',
        'label': 'Socket type',
        'options': <String>[
          'PTB',
          'PTB-SC',
          'TSB',
          'Quadrilateral',
          'Ischial containment',
          'Sub-ischial',
          'Symes / custom',
        ],
      },
      <String, Object?>{
        'key': 'suspension_type',
        'label': 'Suspension type',
        'options': <String>[
          'Sleeve',
          'Suction',
          'Pin / shuttle lock',
          'Elevated vacuum',
          'Supracondylar strap',
          'TES belt / Silesian belt',
          'Pelvic band',
        ],
      },
      <String, Object?>{
        'key': 'liner',
        'label': 'Liner',
        'options': <String>[
          'None',
          'Pelite / soft insert',
          'Silicone',
          'TPE gel',
          'Urethane',
        ],
      },
      <String, Object?>{
        'key': 'locking_mechanism',
        'label': 'Locking mechanism',
        'options': <String>[
          'None',
          'Shuttle / pin lock',
          'Lanyard',
          'One-way suction valve',
          'Magnetic lock',
        ],
      },
      <String, Object?>{
        'key': 'knee_mechanism',
        'label': 'Knee mechanism',
        'options': <String>[
          'Not applicable',
          'Constant friction',
          'Manual locking',
          'Weight-activated stance control',
          'Polycentric',
          'Hydraulic / pneumatic',
          'Microprocessor knee (MPK)',
        ],
      },
      <String, Object?>{
        'key': 'foot_type',
        'label': 'Foot type',
        'options': <String>[
          'SACH',
          'Single-axis',
          'Multi-axis',
          'Dynamic response / ESR',
          'Carbon fibre',
          'Microprocessor foot',
        ],
      },
      <String, Object?>{
        'key': 'control_mechanism',
        'label': 'Control mechanism',
        'options': <String>[
          'Body powered',
          'Myoelectric',
          'Hybrid',
          'Passive cosmetic',
          'Externally powered',
        ],
      },
      <String, Object?>{
        'key': 'cosmetic_covering',
        'label': 'Cosmetic covering',
        'options': <String>[
          'None / exoskeletal',
          'Foam cover',
          'Silicone skin',
        ],
      },
      <String, Object?>{
        'key': 'components',
        'label': 'Components / notes',
        'options': <String>[],
      },
    ],
  };

  static const Map<String, Object?> _orthoticSchema = <String, Object?>{
    'fields': <Map<String, Object?>>[
      <String, Object?>{
        'key': 'material',
        'label': 'Primary material',
        'options': <String>[
          'Polypropylene',
          'Polyethylene',
          'Carbon fibre',
          'Laminated composite',
          'Metal & leather',
          'EVA / soft foam',
          'Thermoplastic (low-temp)',
        ],
      },
      <String, Object?>{
        'key': 'joint_type',
        'label': 'Joint / hinge type',
        'options': <String>[
          'None (solid)',
          'Free motion',
          'Assisted / spring',
          'Limited motion',
          'Locked / drop lock',
          'Stance-control',
          'ROM adjustable',
        ],
      },
      <String, Object?>{
        'key': 'strapping',
        'label': 'Strapping / closure',
        'options': <String>[
          'Velcro hook-and-loop',
          'Padded leather / buckle',
          'BOA dial',
          'Elastic wrap',
          'Anterior shell / lacing',
        ],
      },
      <String, Object?>{
        'key': 'liner_padding',
        'label': 'Liner / padding',
        'options': <String>[
          'None',
          'Aliplast / Plastazote',
          'EVA foam',
          'Pelite',
          'Soft fabric liner',
          'Silicone pad',
        ],
      },
      <String, Object?>{
        'key': 'trimlines',
        'label': 'Trimlines / modifications',
        'options': <String>[],
      },
      <String, Object?>{
        'key': 'components',
        'label': 'Components / notes',
        'options': <String>[],
      },
    ],
  };

  /// All 11 configured device categories.
  static const List<SeedDeviceCategory> categories = <SeedDeviceCategory>[
    // Prosthetics (2)
    SeedDeviceCategory(
      id: 'cat-pros-upper',
      domain: 'prosthetics',
      anatomicalRegion: 'upper_limb',
      name: 'Upper limb prosthetics',
      code: 'PROS-UL',
      sortOrder: 10,
    ),
    SeedDeviceCategory(
      id: 'cat-pros-lower',
      domain: 'prosthetics',
      anatomicalRegion: 'lower_limb',
      name: 'Lower limb prosthetics',
      code: 'PROS-LL',
      sortOrder: 20,
    ),
    // Orthotics (9)
    SeedDeviceCategory(
      id: 'cat-orth-foot-ankle',
      domain: 'orthotics',
      anatomicalRegion: 'lower_limb',
      name: 'Foot and ankle',
      code: 'ORTH-FA',
      sortOrder: 30,
    ),
    SeedDeviceCategory(
      id: 'cat-orth-knee',
      domain: 'orthotics',
      anatomicalRegion: 'lower_limb',
      name: 'Knee',
      code: 'ORTH-KN',
      sortOrder: 40,
    ),
    SeedDeviceCategory(
      id: 'cat-orth-kafo',
      domain: 'orthotics',
      anatomicalRegion: 'lower_limb',
      name: 'KAFO',
      code: 'ORTH-KAFO',
      sortOrder: 50,
    ),
    SeedDeviceCategory(
      id: 'cat-orth-hkafo-hip',
      domain: 'orthotics',
      anatomicalRegion: 'lower_limb',
      name: 'HKAFO / Hip',
      code: 'ORTH-HIP',
      sortOrder: 60,
    ),
    SeedDeviceCategory(
      id: 'cat-orth-spinal',
      domain: 'orthotics',
      anatomicalRegion: 'spine_trunk',
      name: 'Spinal',
      code: 'ORTH-SP',
      sortOrder: 70,
    ),
    SeedDeviceCategory(
      id: 'cat-orth-shoulder',
      domain: 'orthotics',
      anatomicalRegion: 'upper_limb',
      name: 'Shoulder',
      code: 'ORTH-SH',
      sortOrder: 80,
    ),
    SeedDeviceCategory(
      id: 'cat-orth-elbow',
      domain: 'orthotics',
      anatomicalRegion: 'upper_limb',
      name: 'Elbow',
      code: 'ORTH-EL',
      sortOrder: 90,
    ),
    SeedDeviceCategory(
      id: 'cat-orth-wrist-hand',
      domain: 'orthotics',
      anatomicalRegion: 'upper_limb',
      name: 'Wrist and hand',
      code: 'ORTH-WH',
      sortOrder: 100,
    ),
    SeedDeviceCategory(
      id: 'cat-orth-cranial',
      domain: 'orthotics',
      anatomicalRegion: 'cranial',
      name: 'Cranial',
      code: 'ORTH-CR',
      sortOrder: 110,
    ),
  ];

  /// All 91 specified prosthetic and orthotic devices.
  static const List<SeedDevice> devices = <SeedDevice>[
    // Prosthetics — Upper limb (10)
    SeedDevice(
      id: 'dev-pros-ul-partial-finger',
      categoryId: 'cat-pros-upper',
      name: 'Partial finger',
      code: 'PF',
      designSchema: _upperProstheticSchema,
    ),
    SeedDevice(
      id: 'dev-pros-ul-finger',
      categoryId: 'cat-pros-upper',
      name: 'Finger prosthesis',
      code: 'FING',
      designSchema: _upperProstheticSchema,
    ),
    SeedDevice(
      id: 'dev-pros-ul-thumb',
      categoryId: 'cat-pros-upper',
      name: 'Thumb prosthesis',
      code: 'THB',
      designSchema: _upperProstheticSchema,
    ),
    SeedDevice(
      id: 'dev-pros-ul-partial-hand',
      categoryId: 'cat-pros-upper',
      name: 'Partial hand',
      code: 'PH',
      designSchema: _upperProstheticSchema,
    ),
    SeedDevice(
      id: 'dev-pros-ul-wrist-disart',
      categoryId: 'cat-pros-upper',
      name: 'Wrist disarticulation',
      code: 'WD',
      designSchema: _upperProstheticSchema,
    ),
    SeedDevice(
      id: 'dev-pros-ul-be',
      categoryId: 'cat-pros-upper',
      name: 'Transradial / Below elbow (BE)',
      code: 'BE',
      designSchema: _upperProstheticSchema,
    ),
    SeedDevice(
      id: 'dev-pros-ul-elbow-disart',
      categoryId: 'cat-pros-upper',
      name: 'Elbow disarticulation',
      code: 'ED',
      designSchema: _upperProstheticSchema,
    ),
    SeedDevice(
      id: 'dev-pros-ul-ae',
      categoryId: 'cat-pros-upper',
      name: 'Transhumeral / Above elbow (AE)',
      code: 'AE',
      designSchema: _upperProstheticSchema,
    ),
    SeedDevice(
      id: 'dev-pros-ul-shoulder-disart',
      categoryId: 'cat-pros-upper',
      name: 'Shoulder disarticulation',
      code: 'SD',
      designSchema: _upperProstheticSchema,
    ),
    SeedDevice(
      id: 'dev-pros-ul-forequarter',
      categoryId: 'cat-pros-upper',
      name: 'Forequarter / Interscapulothoracic',
      code: 'FQ',
      designSchema: _upperProstheticSchema,
    ),

    // Prosthetics — Lower limb (9)
    SeedDevice(
      id: 'dev-pros-ll-partial-foot',
      categoryId: 'cat-pros-lower',
      name: 'Partial foot',
      code: 'PFT',
      designSchema: _lowerProstheticSchema,
    ),
    SeedDevice(
      id: 'dev-pros-ll-symes',
      categoryId: 'cat-pros-lower',
      name: 'Symes',
      code: 'SYM',
      designSchema: _lowerProstheticSchema,
    ),
    SeedDevice(
      id: 'dev-pros-ll-ankle-disart',
      categoryId: 'cat-pros-lower',
      name: 'Ankle disarticulation',
      code: 'AD',
      designSchema: _lowerProstheticSchema,
    ),
    SeedDevice(
      id: 'dev-pros-ll-bk',
      categoryId: 'cat-pros-lower',
      name: 'Transtibial / Below knee (BK)',
      code: 'BK',
      designSchema: _lowerProstheticSchema,
    ),
    SeedDevice(
      id: 'dev-pros-ll-knee-disart',
      categoryId: 'cat-pros-lower',
      name: 'Knee disarticulation',
      code: 'KD',
      designSchema: _lowerProstheticSchema,
    ),
    SeedDevice(
      id: 'dev-pros-ll-ak',
      categoryId: 'cat-pros-lower',
      name: 'Transfemoral / Above knee (AK)',
      code: 'AK',
      designSchema: _lowerProstheticSchema,
    ),
    SeedDevice(
      id: 'dev-pros-ll-hip-disart',
      categoryId: 'cat-pros-lower',
      name: 'Hip disarticulation',
      code: 'HD',
      designSchema: _lowerProstheticSchema,
    ),
    SeedDevice(
      id: 'dev-pros-ll-hemipelvectomy',
      categoryId: 'cat-pros-lower',
      name: 'Hemipelvectomy',
      code: 'HP',
      designSchema: _lowerProstheticSchema,
    ),
    SeedDevice(
      id: 'dev-pros-ll-rotationplasty',
      categoryId: 'cat-pros-lower',
      name: 'Rotationplasty',
      code: 'ROT',
      designSchema: _lowerProstheticSchema,
    ),

    // Orthotics — Foot and ankle (16)
    SeedDevice(
      id: 'dev-orth-fa-fo',
      categoryId: 'cat-orth-foot-ankle',
      name: 'FO',
      code: 'FO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-fa-functional-fo',
      categoryId: 'cat-orth-foot-ankle',
      name: 'Functional FO',
      code: 'FFO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-fa-accommodative-fo',
      categoryId: 'cat-orth-foot-ankle',
      name: 'Accommodative FO',
      code: 'AFO-ACC',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-fa-ucbl',
      categoryId: 'cat-orth-foot-ankle',
      name: 'UCBL',
      code: 'UCBL',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-fa-smo',
      categoryId: 'cat-orth-foot-ankle',
      name: 'SMO',
      code: 'SMO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-fa-afo',
      categoryId: 'cat-orth-foot-ankle',
      name: 'AFO',
      code: 'AFO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-fa-solid-afo',
      categoryId: 'cat-orth-foot-ankle',
      name: 'Solid AFO',
      code: 'SAFO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-fa-articulated-afo',
      categoryId: 'cat-orth-foot-ankle',
      name: 'Articulated AFO',
      code: 'AAFO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-fa-pls-afo',
      categoryId: 'cat-orth-foot-ankle',
      name: 'PLS AFO',
      code: 'PLS',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-fa-grafo',
      categoryId: 'cat-orth-foot-ankle',
      name: 'GRAFO',
      code: 'GRAFO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-fa-carbon-afo',
      categoryId: 'cat-orth-foot-ankle',
      name: 'Carbon fibre AFO',
      code: 'CAFO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-fa-night-splint',
      categoryId: 'cat-orth-foot-ankle',
      name: 'Night splint',
      code: 'NS',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-fa-crow',
      categoryId: 'cat-orth-foot-ankle',
      name: 'CROW',
      code: 'CROW',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-fa-arizona',
      categoryId: 'cat-orth-foot-ankle',
      name: 'Arizona brace',
      code: 'ARZ',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-fa-ankle-gauntlet',
      categoryId: 'cat-orth-foot-ankle',
      name: 'Ankle gauntlet',
      code: 'AG',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-fa-foot-drop',
      categoryId: 'cat-orth-foot-ankle',
      name: 'Foot-drop orthosis',
      code: 'FDO',
      designSchema: _orthoticSchema,
    ),

    // Orthotics — Knee (9)
    SeedDevice(
      id: 'dev-orth-kn-ko',
      categoryId: 'cat-orth-knee',
      name: 'KO',
      code: 'KO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-kn-immobilizer',
      categoryId: 'cat-orth-knee',
      name: 'Knee immobilizer',
      code: 'KI',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-kn-hinged',
      categoryId: 'cat-orth-knee',
      name: 'Hinged knee brace',
      code: 'HKB',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-kn-rom',
      categoryId: 'cat-orth-knee',
      name: 'ROM brace',
      code: 'KROM',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-kn-acl',
      categoryId: 'cat-orth-knee',
      name: 'ACL brace',
      code: 'ACL',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-kn-pcl',
      categoryId: 'cat-orth-knee',
      name: 'PCL brace',
      code: 'PCL',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-kn-unloader',
      categoryId: 'cat-orth-knee',
      name: 'Unloader brace',
      code: 'UNL',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-kn-patellar',
      categoryId: 'cat-orth-knee',
      name: 'Patellar stabilizer',
      code: 'PAT',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-kn-recurvatum',
      categoryId: 'cat-orth-knee',
      name: 'Recurvatum control brace',
      code: 'REC',
      designSchema: _orthoticSchema,
    ),

    // Orthotics — KAFO (6)
    SeedDevice(
      id: 'dev-orth-kafo-locked',
      categoryId: 'cat-orth-kafo',
      name: 'Locked KAFO',
      code: 'L-KAFO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-kafo-stance-control',
      categoryId: 'cat-orth-kafo',
      name: 'Stance-control KAFO',
      code: 'SC-KAFO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-kafo-rgo',
      categoryId: 'cat-orth-kafo',
      name: 'Reciprocal gait orthosis',
      code: 'RGO-K',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-kafo-metal',
      categoryId: 'cat-orth-kafo',
      name: 'Metal KAFO',
      code: 'M-KAFO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-kafo-thermoplastic',
      categoryId: 'cat-orth-kafo',
      name: 'Thermoplastic KAFO',
      code: 'T-KAFO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-kafo-grafo',
      categoryId: 'cat-orth-kafo',
      name: 'GRAFO-based KAFO',
      code: 'G-KAFO',
      designSchema: _orthoticSchema,
    ),

    // Orthotics — HKAFO / Hip (6)
    SeedDevice(
      id: 'dev-orth-hip-hkafo',
      categoryId: 'cat-orth-hkafo-hip',
      name: 'HKAFO',
      code: 'HKAFO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-hip-abduction',
      categoryId: 'cat-orth-hkafo-hip',
      name: 'Hip abduction orthosis',
      code: 'HAO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-hip-positioning',
      categoryId: 'cat-orth-hkafo-hip',
      name: 'Hip positioning orthosis',
      code: 'HPO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-hip-spica',
      categoryId: 'cat-orth-hkafo-hip',
      name: 'Hip spica',
      code: 'HS',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-hip-knee',
      categoryId: 'cat-orth-hkafo-hip',
      name: 'Hip-knee orthosis',
      code: 'HKO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-hip-rgo',
      categoryId: 'cat-orth-hkafo-hip',
      name: 'RGO',
      code: 'RGO',
      designSchema: _orthoticSchema,
    ),

    // Orthotics — Spinal (13)
    SeedDevice(
      id: 'dev-orth-sp-cervical-collar',
      categoryId: 'cat-orth-spinal',
      name: 'Cervical collar',
      code: 'CC',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-sp-philadelphia',
      categoryId: 'cat-orth-spinal',
      name: 'Philadelphia collar',
      code: 'PHIL',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-sp-somi',
      categoryId: 'cat-orth-spinal',
      name: 'SOMI',
      code: 'SOMI',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-sp-minerva',
      categoryId: 'cat-orth-spinal',
      name: 'Minerva',
      code: 'MIN',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-sp-cto',
      categoryId: 'cat-orth-spinal',
      name: 'CTO',
      code: 'CTO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-sp-tlso',
      categoryId: 'cat-orth-spinal',
      name: 'TLSO',
      code: 'TLSO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-sp-lso',
      categoryId: 'cat-orth-spinal',
      name: 'LSO',
      code: 'LSO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-sp-jewett',
      categoryId: 'cat-orth-spinal',
      name: 'Jewett',
      code: 'JEW',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-sp-cash',
      categoryId: 'cat-orth-spinal',
      name: 'CASH',
      code: 'CASH',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-sp-milwaukee',
      categoryId: 'cat-orth-spinal',
      name: 'Milwaukee',
      code: 'MIL',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-sp-boston',
      categoryId: 'cat-orth-spinal',
      name: 'Boston brace',
      code: 'BOS',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-sp-scoliosis',
      categoryId: 'cat-orth-spinal',
      name: 'Scoliosis brace',
      code: 'SCO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-sp-custom',
      categoryId: 'cat-orth-spinal',
      name: 'Custom spinal orthosis',
      code: 'CSO',
      designSchema: _orthoticSchema,
    ),

    // Orthotics — Shoulder (4)
    SeedDevice(
      id: 'dev-orth-sh-immobilizer',
      categoryId: 'cat-orth-shoulder',
      name: 'Shoulder immobilizer',
      code: 'SI',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-sh-abduction',
      categoryId: 'cat-orth-shoulder',
      name: 'Abduction orthosis',
      code: 'SAO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-sh-sling',
      categoryId: 'cat-orth-shoulder',
      name: 'Sling',
      code: 'SLG',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-sh-clavicle',
      categoryId: 'cat-orth-shoulder',
      name: 'Clavicle brace',
      code: 'CLV',
      designSchema: _orthoticSchema,
    ),

    // Orthotics — Elbow (4)
    SeedDevice(
      id: 'dev-orth-el-immobilizer',
      categoryId: 'cat-orth-elbow',
      name: 'Elbow immobilizer',
      code: 'EI',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-el-rom',
      categoryId: 'cat-orth-elbow',
      name: 'Elbow ROM orthosis',
      code: 'EROM',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-el-static',
      categoryId: 'cat-orth-elbow',
      name: 'Static elbow orthosis',
      code: 'SEO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-el-dynamic',
      categoryId: 'cat-orth-elbow',
      name: 'Dynamic elbow orthosis',
      code: 'DEO',
      designSchema: _orthoticSchema,
    ),

    // Orthotics — Wrist and hand (12)
    SeedDevice(
      id: 'dev-orth-wh-who',
      categoryId: 'cat-orth-wrist-hand',
      name: 'WHO',
      code: 'WHO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-wh-cock-up',
      categoryId: 'cat-orth-wrist-hand',
      name: 'Wrist cock-up',
      code: 'WCU',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-wh-resting-hand',
      categoryId: 'cat-orth-wrist-hand',
      name: 'Resting hand splint',
      code: 'RHS',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-wh-functional-hand',
      categoryId: 'cat-orth-wrist-hand',
      name: 'Functional hand splint',
      code: 'FHS',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-wh-thumb-spica',
      categoryId: 'cat-orth-wrist-hand',
      name: 'Thumb spica',
      code: 'TS',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-wh-opponens',
      categoryId: 'cat-orth-wrist-hand',
      name: 'Opponens splint',
      code: 'OPP',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-wh-ulnar-gutter',
      categoryId: 'cat-orth-wrist-hand',
      name: 'Ulnar gutter',
      code: 'UG',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-wh-radial-gutter',
      categoryId: 'cat-orth-wrist-hand',
      name: 'Radial gutter',
      code: 'RG',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-wh-finger-ext',
      categoryId: 'cat-orth-wrist-hand',
      name: 'Finger extension splint',
      code: 'FES',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-wh-dynamic-finger',
      categoryId: 'cat-orth-wrist-hand',
      name: 'Dynamic finger orthosis',
      code: 'DFO',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-wh-mallet',
      categoryId: 'cat-orth-wrist-hand',
      name: 'Mallet finger splint',
      code: 'MFS',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-wh-trigger',
      categoryId: 'cat-orth-wrist-hand',
      name: 'Trigger finger splint',
      code: 'TFS',
      designSchema: _orthoticSchema,
    ),

    // Orthotics — Cranial (2)
    SeedDevice(
      id: 'dev-orth-cr-remolding',
      categoryId: 'cat-orth-cranial',
      name: 'Cranial remolding helmet',
      code: 'CRH',
      designSchema: _orthoticSchema,
    ),
    SeedDevice(
      id: 'dev-orth-cr-protective',
      categoryId: 'cat-orth-cranial',
      name: 'Protective cranial helmet',
      code: 'PCH',
      designSchema: _orthoticSchema,
    ),
  ];
}
