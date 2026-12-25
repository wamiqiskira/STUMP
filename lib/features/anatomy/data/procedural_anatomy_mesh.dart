import '../domain/anatomy_models.dart';

/// Capsule/ellipsoid segment representing an anatomical region in 3D model space.
class AnatomySegment {
  const AnatomySegment({
    required this.name,
    required this.start,
    required this.end,
    required this.radiusStart,
    required this.radiusEnd,
    this.side = 'midline', // left | right | midline
    this.colorValue = 0xFFCBD5E1,
  });

  final String name;
  final Vec3 start;
  final Vec3 end;
  final double radiusStart;
  final double radiusEnd;
  final String side;
  final int colorValue;
}

/// Pure CC0 procedural 3D meshes for all 8 required anatomical models (Part 10.1).
class ProceduralAnatomyMesh {
  ProceduralAnatomyMesh._();

  static List<AnatomySegment> segmentsFor(AnatomyModelId model) {
    switch (model) {
      case AnatomyModelId.fullBody:
        return _fullBodySegments;
      case AnatomyModelId.lowerLimb:
        return _lowerLimbSegments;
      case AnatomyModelId.upperLimb:
        return _upperLimbSegments;
      case AnatomyModelId.foot:
        return _footSegments;
      case AnatomyModelId.hand:
        return _handSegments;
      case AnatomyModelId.spine:
        return _spineSegments;
      case AnatomyModelId.pelvis:
        return _pelvisSegments;
      case AnatomyModelId.paediatric:
        return _paediatricSegments;
    }
  }

  static const List<AnatomySegment> _fullBodySegments = <AnatomySegment>[
    // Head & neck
    AnatomySegment(
      name: 'Head',
      start: Vec3(0, 0.90, 0),
      end: Vec3(0, 0.72, 0),
      radiusStart: 0.11,
      radiusEnd: 0.095,
      colorValue: 0xFFE2E8F0,
    ),
    AnatomySegment(
      name: 'Neck',
      start: Vec3(0, 0.72, 0),
      end: Vec3(0, 0.62, 0),
      radiusStart: 0.06,
      radiusEnd: 0.075,
    ),
    // Torso
    AnatomySegment(
      name: 'Thorax',
      start: Vec3(0, 0.60, 0),
      end: Vec3(0, 0.25, 0),
      radiusStart: 0.20,
      radiusEnd: 0.16,
      colorValue: 0xFFCBD5E1,
    ),
    AnatomySegment(
      name: 'Abdomen & Pelvis',
      start: Vec3(0, 0.25, 0),
      end: Vec3(0, 0.02, 0),
      radiusStart: 0.16,
      radiusEnd: 0.18,
      colorValue: 0xFF94A3B8,
    ),
    // Right arm
    AnatomySegment(
      name: 'Upper arm (R)',
      start: Vec3(0.25, 0.56, 0),
      end: Vec3(0.32, 0.22, 0),
      radiusStart: 0.065,
      radiusEnd: 0.055,
      side: 'right',
    ),
    AnatomySegment(
      name: 'Forearm (R)',
      start: Vec3(0.32, 0.22, 0),
      end: Vec3(0.36, -0.08, 0.04),
      radiusStart: 0.052,
      radiusEnd: 0.036,
      side: 'right',
    ),
    AnatomySegment(
      name: 'Hand (R)',
      start: Vec3(0.36, -0.08, 0.04),
      end: Vec3(0.37, -0.22, 0.05),
      radiusStart: 0.042,
      radiusEnd: 0.03,
      side: 'right',
    ),
    // Left arm
    AnatomySegment(
      name: 'Upper arm (L)',
      start: Vec3(-0.25, 0.56, 0),
      end: Vec3(-0.32, 0.22, 0),
      radiusStart: 0.065,
      radiusEnd: 0.055,
      side: 'left',
    ),
    AnatomySegment(
      name: 'Forearm (L)',
      start: Vec3(-0.32, 0.22, 0),
      end: Vec3(-0.36, -0.08, 0.04),
      radiusStart: 0.052,
      radiusEnd: 0.036,
      side: 'left',
    ),
    AnatomySegment(
      name: 'Hand (L)',
      start: Vec3(-0.36, -0.08, 0.04),
      end: Vec3(-0.37, -0.22, 0.05),
      radiusStart: 0.042,
      radiusEnd: 0.03,
      side: 'left',
    ),
    // Right leg
    AnatomySegment(
      name: 'Thigh (R)',
      start: Vec3(0.12, 0.0, 0),
      end: Vec3(0.12, -0.40, 0.01),
      radiusStart: 0.10,
      radiusEnd: 0.072,
      side: 'right',
    ),
    AnatomySegment(
      name: 'Shank (R)',
      start: Vec3(0.12, -0.40, 0.01),
      end: Vec3(0.12, -0.82, -0.01),
      radiusStart: 0.07,
      radiusEnd: 0.045,
      side: 'right',
    ),
    AnatomySegment(
      name: 'Foot (R)',
      start: Vec3(0.12, -0.85, -0.03),
      end: Vec3(0.12, -0.86, 0.18),
      radiusStart: 0.046,
      radiusEnd: 0.036,
      side: 'right',
    ),
    // Left leg
    AnatomySegment(
      name: 'Thigh (L)',
      start: Vec3(-0.12, 0.0, 0),
      end: Vec3(-0.12, -0.40, 0.01),
      radiusStart: 0.10,
      radiusEnd: 0.072,
      side: 'left',
    ),
    AnatomySegment(
      name: 'Shank (L)',
      start: Vec3(-0.12, -0.40, 0.01),
      end: Vec3(-0.12, -0.82, -0.01),
      radiusStart: 0.07,
      radiusEnd: 0.045,
      side: 'left',
    ),
    AnatomySegment(
      name: 'Foot (L)',
      start: Vec3(-0.12, -0.85, -0.03),
      end: Vec3(-0.12, -0.86, 0.18),
      radiusStart: 0.046,
      radiusEnd: 0.036,
      side: 'left',
    ),
  ];

  static const List<AnatomySegment> _lowerLimbSegments = <AnatomySegment>[
    AnatomySegment(
      name: 'Pelvic base',
      start: Vec3(0.0, 0.80, 0),
      end: Vec3(0.24, 0.72, 0),
      radiusStart: 0.14,
      radiusEnd: 0.16,
      colorValue: 0xFF94A3B8,
    ),
    AnatomySegment(
      name: 'Proximal thigh',
      start: Vec3(0.14, 0.72, 0),
      end: Vec3(0.14, 0.12, 0.02),
      radiusStart: 0.19,
      radiusEnd: 0.14,
      side: 'right',
    ),
    AnatomySegment(
      name: 'Knee joint',
      start: Vec3(0.14, 0.12, 0.02),
      end: Vec3(0.14, -0.04, 0.02),
      radiusStart: 0.145,
      radiusEnd: 0.13,
      side: 'right',
      colorValue: 0xFFE2E8F0,
    ),
    AnatomySegment(
      name: 'Tibia / calf',
      start: Vec3(0.14, -0.04, 0.02),
      end: Vec3(0.14, -0.73, -0.01),
      radiusStart: 0.135,
      radiusEnd: 0.085,
      side: 'right',
    ),
    AnatomySegment(
      name: 'Foot',
      start: Vec3(0.14, -0.78, -0.08),
      end: Vec3(0.14, -0.80, 0.32),
      radiusStart: 0.08,
      radiusEnd: 0.06,
      side: 'right',
    ),
  ];

  static const List<AnatomySegment> _upperLimbSegments = <AnatomySegment>[
    AnatomySegment(
      name: 'Shoulder girdle',
      start: Vec3(-0.08, 0.72, 0),
      end: Vec3(0.16, 0.68, 0),
      radiusStart: 0.12,
      radiusEnd: 0.15,
      colorValue: 0xFF94A3B8,
    ),
    AnatomySegment(
      name: 'Humerus / upper arm',
      start: Vec3(0.14, 0.66, 0),
      end: Vec3(0.14, 0.06, 0.01),
      radiusStart: 0.125,
      radiusEnd: 0.105,
      side: 'right',
    ),
    AnatomySegment(
      name: 'Elbow',
      start: Vec3(0.14, 0.06, 0.01),
      end: Vec3(0.14, -0.05, 0.01),
      radiusStart: 0.11,
      radiusEnd: 0.10,
      side: 'right',
      colorValue: 0xFFE2E8F0,
    ),
    AnatomySegment(
      name: 'Forearm',
      start: Vec3(0.14, -0.05, 0.01),
      end: Vec3(0.16, -0.60, 0.04),
      radiusStart: 0.10,
      radiusEnd: 0.072,
      side: 'right',
    ),
    AnatomySegment(
      name: 'Hand',
      start: Vec3(0.16, -0.60, 0.04),
      end: Vec3(0.16, -0.84, 0.06),
      radiusStart: 0.08,
      radiusEnd: 0.05,
      side: 'right',
    ),
  ];

  static const List<AnatomySegment> _footSegments = <AnatomySegment>[
    AnatomySegment(
      name: 'Distal tibia',
      start: Vec3(0, 0.68, -0.14),
      end: Vec3(0, 0.28, -0.12),
      radiusStart: 0.13,
      radiusEnd: 0.145,
      side: 'right',
    ),
    AnatomySegment(
      name: 'Calcaneus / hindfoot',
      start: Vec3(0, 0.12, -0.34),
      end: Vec3(0, 0.10, -0.06),
      radiusStart: 0.13,
      radiusEnd: 0.15,
      side: 'right',
      colorValue: 0xFFE2E8F0,
    ),
    AnatomySegment(
      name: 'Midfoot arch',
      start: Vec3(0, 0.10, -0.06),
      end: Vec3(0, 0.06, 0.22),
      radiusStart: 0.145,
      radiusEnd: 0.165,
      side: 'right',
    ),
    AnatomySegment(
      name: 'Forefoot / toes',
      start: Vec3(0, 0.06, 0.22),
      end: Vec3(0, 0.04, 0.44),
      radiusStart: 0.165,
      radiusEnd: 0.135,
      side: 'right',
    ),
  ];

  static const List<AnatomySegment> _handSegments = <AnatomySegment>[
    AnatomySegment(
      name: 'Distal forearm',
      start: Vec3(0, -0.78, 0),
      end: Vec3(0, -0.40, 0),
      radiusStart: 0.13,
      radiusEnd: 0.15,
      side: 'right',
    ),
    AnatomySegment(
      name: 'Palm / metacarpals',
      start: Vec3(0, -0.40, 0),
      end: Vec3(0, 0.06, 0),
      radiusStart: 0.17,
      radiusEnd: 0.21,
      side: 'right',
      colorValue: 0xFFE2E8F0,
    ),
    AnatomySegment(
      name: 'Thumb',
      start: Vec3(-0.20, -0.24, 0.04),
      end: Vec3(-0.42, 0.06, 0.12),
      radiusStart: 0.065,
      radiusEnd: 0.048,
      side: 'right',
    ),
    AnatomySegment(
      name: 'Index',
      start: Vec3(-0.14, 0.06, 0),
      end: Vec3(-0.16, 0.56, 0),
      radiusStart: 0.048,
      radiusEnd: 0.036,
      side: 'right',
    ),
    AnatomySegment(
      name: 'Middle',
      start: Vec3(-0.02, 0.08, 0),
      end: Vec3(-0.02, 0.64, 0),
      radiusStart: 0.050,
      radiusEnd: 0.036,
      side: 'right',
    ),
    AnatomySegment(
      name: 'Ring',
      start: Vec3(0.10, 0.06, 0),
      end: Vec3(0.12, 0.56, 0),
      radiusStart: 0.046,
      radiusEnd: 0.034,
      side: 'right',
    ),
    AnatomySegment(
      name: 'Little',
      start: Vec3(0.20, 0.02, 0),
      end: Vec3(0.24, 0.42, 0),
      radiusStart: 0.040,
      radiusEnd: 0.030,
      side: 'right',
    ),
  ];

  static const List<AnatomySegment> _spineSegments = <AnatomySegment>[
    AnatomySegment(
      name: 'Cervical',
      start: Vec3(0, 0.80, -0.02),
      end: Vec3(0, 0.58, -0.08),
      radiusStart: 0.08,
      radiusEnd: 0.095,
      colorValue: 0xFFE2E8F0,
    ),
    AnatomySegment(
      name: 'Thoracic ribcage',
      start: Vec3(0, 0.58, -0.04),
      end: Vec3(0, 0.06, -0.02),
      radiusStart: 0.24,
      radiusEnd: 0.22,
      colorValue: 0xFFCBD5E1,
    ),
    AnatomySegment(
      name: 'Lumbar trunk',
      start: Vec3(0, 0.06, -0.02),
      end: Vec3(0, -0.34, 0.0),
      radiusStart: 0.21,
      radiusEnd: 0.22,
    ),
    AnatomySegment(
      name: 'Sacrum / pelvis',
      start: Vec3(0, -0.34, 0.0),
      end: Vec3(0, -0.62, -0.02),
      radiusStart: 0.24,
      radiusEnd: 0.20,
      colorValue: 0xFF94A3B8,
    ),
  ];

  static const List<AnatomySegment> _pelvisSegments = <AnatomySegment>[
    AnatomySegment(
      name: 'Iliac ring',
      start: Vec3(-0.34, 0.16, 0.0),
      end: Vec3(0.34, 0.16, 0.0),
      radiusStart: 0.16,
      radiusEnd: 0.16,
      colorValue: 0xFFCBD5E1,
    ),
    AnatomySegment(
      name: 'Pelvic basin',
      start: Vec3(0, 0.12, 0),
      end: Vec3(0, -0.22, -0.02),
      radiusStart: 0.28,
      radiusEnd: 0.22,
      colorValue: 0xFF94A3B8,
    ),
    AnatomySegment(
      name: 'Femur (R)',
      start: Vec3(0.24, -0.14, 0.0),
      end: Vec3(0.26, -0.68, 0.0),
      radiusStart: 0.13,
      radiusEnd: 0.105,
      side: 'right',
    ),
    AnatomySegment(
      name: 'Femur (L)',
      start: Vec3(-0.24, -0.14, 0.0),
      end: Vec3(-0.26, -0.68, 0.0),
      radiusStart: 0.13,
      radiusEnd: 0.105,
      side: 'left',
    ),
  ];

  static const List<AnatomySegment> _paediatricSegments = <AnatomySegment>[
    AnatomySegment(
      name: 'Head (paediatric ratio)',
      start: Vec3(0, 0.86, 0),
      end: Vec3(0, 0.56, 0),
      radiusStart: 0.17,
      radiusEnd: 0.145,
      colorValue: 0xFFE2E8F0,
    ),
    AnatomySegment(
      name: 'Torso',
      start: Vec3(0, 0.54, 0),
      end: Vec3(0, 0.06, 0),
      radiusStart: 0.19,
      radiusEnd: 0.175,
    ),
    AnatomySegment(
      name: 'Arm (R)',
      start: Vec3(0.22, 0.48, 0),
      end: Vec3(0.30, 0.04, 0.04),
      radiusStart: 0.055,
      radiusEnd: 0.042,
      side: 'right',
    ),
    AnatomySegment(
      name: 'Arm (L)',
      start: Vec3(-0.22, 0.48, 0),
      end: Vec3(-0.30, 0.04, 0.04),
      radiusStart: 0.055,
      radiusEnd: 0.042,
      side: 'left',
    ),
    AnatomySegment(
      name: 'Leg (R)',
      start: Vec3(0.11, 0.06, 0),
      end: Vec3(0.12, -0.72, 0.0),
      radiusStart: 0.088,
      radiusEnd: 0.056,
      side: 'right',
    ),
    AnatomySegment(
      name: 'Leg (L)',
      start: Vec3(-0.11, 0.06, 0),
      end: Vec3(-0.12, -0.72, 0.0),
      radiusStart: 0.088,
      radiusEnd: 0.056,
      side: 'left',
    ),
  ];
}
