import 'dart:convert';
import 'dart:math' as math;

/// All 8 anatomical models required by Part 10.1.
enum AnatomyModelId {
  fullBody('full_body', 'Full human body'),
  upperLimb('upper_limb', 'Upper limb'),
  lowerLimb('lower_limb', 'Lower limb'),
  foot('foot', 'Foot & ankle'),
  hand('hand', 'Hand & wrist'),
  spine('spine', 'Spine & trunk'),
  pelvis('pelvis', 'Pelvis & hip'),
  paediatric('paediatric', 'Paediatric body');

  const AnatomyModelId(this.value, this.label);
  final String value;
  final String label;

  static AnatomyModelId fromValue(String raw) {
    return AnatomyModelId.values.firstWhere(
      (m) => m.value == raw,
      orElse: () => AnatomyModelId.fullBody,
    );
  }
}

/// Camera view presets required by Part 10.2.
enum AnatomyCameraPreset {
  anterior('anterior', 'Anterior', 0.0, 0.0),
  posterior('posterior', 'Posterior', math.pi, 0.0),
  medial('medial', 'Medial', -math.pi / 2, 0.05),
  lateral('lateral', 'Lateral', math.pi / 2, 0.05),
  reset('reset', 'Reset', 0.3, 0.12);

  const AnatomyCameraPreset(this.value, this.label, this.yaw, this.pitch);
  final String value;
  final String label;
  final double yaw;
  final double pitch;
}

/// Immutable 3D point in standardized model-local anatomical coordinates.
/// Convention: X = right(+)/left(-), Y = superior(+)/inferior(-), Z = anterior(+)/posterior(-).
class Vec3 {
  const Vec3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  double distanceTo(Vec3 other) {
    final double dx = x - other.x;
    final double dy = y - other.y;
    final double dz = z - other.z;
    return math.sqrt(dx * dx + dy * dy + dz * dz);
  }

  Map<String, double> toJson() => <String, double>{
    'x': double.parse(x.toStringAsFixed(4)),
    'y': double.parse(y.toStringAsFixed(4)),
    'z': double.parse(z.toStringAsFixed(4)),
  };

  factory Vec3.fromJson(Map<String, Object?> json) {
    return Vec3(
      (json['x'] as num?)?.toDouble() ?? 0.0,
      (json['y'] as num?)?.toDouble() ?? 0.0,
      (json['z'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

/// Camera state for interactive 3D anatomy rotation, zoom, and pan.
class AnatomyCameraState {
  const AnatomyCameraState({
    this.yaw = 0.25,
    this.pitch = 0.08,
    this.zoom = 1.0,
    this.panX = 0.0,
    this.panY = 0.0,
  });

  final double yaw;
  final double pitch;
  final double zoom;
  final double panX;
  final double panY;

  AnatomyCameraState copyWith({
    double? yaw,
    double? pitch,
    double? zoom,
    double? panX,
    double? panY,
  }) {
    return AnatomyCameraState(
      yaw: yaw ?? this.yaw,
      pitch: (pitch ?? this.pitch).clamp(-1.35, 1.35),
      zoom: (zoom ?? this.zoom).clamp(0.55, 3.2),
      panX: (panX ?? this.panX).clamp(-260.0, 260.0),
      panY: (panY ?? this.panY).clamp(-260.0, 260.0),
    );
  }

  factory AnatomyCameraState.fromPreset(AnatomyCameraPreset preset) {
    return AnatomyCameraState(yaw: preset.yaw, pitch: preset.pitch, zoom: 1.0);
  }

  /// Rotates a model-local point by yaw (Y-axis) then pitch (X-axis).
  Vec3 rotate(Vec3 v) {
    final double cosY = math.cos(yaw);
    final double sinY = math.sin(yaw);
    final double rx = (v.x * cosY) + (v.z * sinY);
    final double rz = (-v.x * sinY) + (v.z * cosY);

    final double cosP = math.cos(pitch);
    final double sinP = math.sin(pitch);
    final double ry = (v.y * cosP) - (rz * sinP);
    final double fz = (v.y * sinP) + (rz * cosP);
    return Vec3(rx, ry, fz);
  }
}

/// Abstract engine interface keeping 3D rendering pluggable (ARCHITECTURE.md).
abstract class AnatomyViewerEngine {
  String get engineId;
  String get engineLabel;
  bool get supportsOfflineProceduralGeometry;
}

/// Concrete engine identifier for our offline CC0 procedural 3D perspective renderer.
class Procedural3dAnatomyEngine implements AnatomyViewerEngine {
  const Procedural3dAnatomyEngine();

  @override
  String get engineId => 'procedural_3d_vector_v1';

  @override
  String get engineLabel => 'Offline 3D Anatomical Renderer (CC0 procedural)';

  @override
  bool get supportsOfflineProceduralGeometry => true;
}

/// Serializable annotation geometry for lines, paths, and circumferential planes.
class AnatomyAnnotationGeometry {
  const AnatomyAnnotationGeometry({
    required this.points,
    this.planeY,
    this.planeRadiusX,
    this.planeRadiusZ,
    this.label,
    this.colorValue = 0xFF0F766E,
  });

  final List<Vec3> points;
  final double? planeY;
  final double? planeRadiusX;
  final double? planeRadiusZ;
  final String? label;
  final int colorValue;

  String toJsonString() => jsonEncode(<String, Object?>{
    'points': points.map((Vec3 p) => p.toJson()).toList(),
    if (planeY != null) 'planeY': planeY,
    if (planeRadiusX != null) 'planeRadiusX': planeRadiusX,
    if (planeRadiusZ != null) 'planeRadiusZ': planeRadiusZ,
    if (label != null && label!.trim().isNotEmpty) 'label': label!.trim(),
    'colorValue': colorValue,
  });

  factory AnatomyAnnotationGeometry.fromJsonString(String raw) {
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, Object?>) {
        final List<Object?> rawPts =
            (decoded['points'] as List<Object?>?) ?? const <Object?>[];
        return AnatomyAnnotationGeometry(
          points:
              rawPts
                  .whereType<Map<String, Object?>>()
                  .map(Vec3.fromJson)
                  .toList(),
          planeY: (decoded['planeY'] as num?)?.toDouble(),
          planeRadiusX: (decoded['planeRadiusX'] as num?)?.toDouble(),
          planeRadiusZ: (decoded['planeRadiusZ'] as num?)?.toDouble(),
          label: decoded['label'] as String?,
          colorValue: (decoded['colorValue'] as num?)?.toInt() ?? 0xFF0F766E,
        );
      }
    } catch (_) {
      // ignore malformed json
    }
    return const AnatomyAnnotationGeometry(points: <Vec3>[]);
  }
}
