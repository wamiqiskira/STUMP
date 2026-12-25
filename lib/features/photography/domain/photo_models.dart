import 'dart:convert';
import 'dart:math' as math;

/// Standardized clinical photograph categories (Part 14.1).
enum PhotoCategory {
  anterior('anterior', 'Anterior'),
  posterior('posterior', 'Posterior'),
  medial('medial', 'Medial'),
  lateral('lateral', 'Lateral'),
  residualLimb('residual_limb', 'Residual limb'),
  foot('foot', 'Foot'),
  hand('hand', 'Hand'),
  device('device', 'Device'),
  fitting('fitting', 'Fitting'),
  custom('custom', 'Custom');

  const PhotoCategory(this.value, this.label);
  final String value;
  final String label;

  static PhotoCategory fromValue(String raw) {
    return PhotoCategory.values.firstWhere(
      (c) => c.value == raw,
      orElse: () => PhotoCategory.custom,
    );
  }
}

/// All vector annotation tools required by Part 14.2.
enum AnnotationTool {
  pencil('pencil', 'Pencil'),
  eraser('eraser', 'Eraser'),
  arrow('arrow', 'Arrow'),
  line('line', 'Line'),
  circle('circle', 'Circle'),
  rectangle('rectangle', 'Rectangle'),
  text('text', 'Text label'),
  measurementLine('measurement_line', 'Measurement line'),
  angleMarker('angle_marker', 'Angle marker'),
  anatomicalPoint('anatomical_point', 'Anatomical point'),
  highlight('highlight', 'Highlight');

  const AnnotationTool(this.value, this.label);
  final String value;
  final String label;

  static AnnotationTool fromValue(String raw) {
    return AnnotationTool.values.firstWhere(
      (t) => t.value == raw,
      orElse: () => AnnotationTool.pencil,
    );
  }
}

/// Resolution-independent point normalized to [0.0, 1.0] within image bounds.
class AnnotationPoint {
  const AnnotationPoint({required this.x, required this.y});

  final double x;
  final double y;

  factory AnnotationPoint.fromJson(Map<String, Object?> json) {
    return AnnotationPoint(
      x: (json['x'] as num?)?.toDouble() ?? 0.0,
      y: (json['y'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'x': double.parse(x.toStringAsFixed(5)),
    'y': double.parse(y.toStringAsFixed(5)),
  };

  double distanceTo(AnnotationPoint other) {
    final double dx = x - other.x;
    final double dy = y - other.y;
    return math.sqrt((dx * dx) + (dy * dy));
  }
}

/// Single editable vector annotation element persisted separately from the photo.
class AnnotationElement {
  const AnnotationElement({
    required this.id,
    required this.tool,
    required this.colorValue,
    required this.strokeWidth,
    required this.points,
    this.label,
    this.measurementValue,
    this.measurementUnit,
  });

  final String id;
  final AnnotationTool tool;
  final int colorValue;
  final double strokeWidth;
  final List<AnnotationPoint> points;
  final String? label;
  final String? measurementValue;
  final String? measurementUnit;

  /// Computes interior angle in degrees for a 3-point angle marker (A-vertex-B).
  double? get angleDegrees {
    if (points.length < 3) return null;
    final AnnotationPoint a = points[0];
    final AnnotationPoint vertex = points[1];
    final AnnotationPoint b = points[2];
    final double v1x = a.x - vertex.x;
    final double v1y = a.y - vertex.y;
    final double v2x = b.x - vertex.x;
    final double v2y = b.y - vertex.y;
    final double mag1 = math.sqrt(v1x * v1x + v1y * v1y);
    final double mag2 = math.sqrt(v2x * v2x + v2y * v2y);
    if (mag1 < 1e-6 || mag2 < 1e-6) return null;
    final double dot = ((v1x * v2x) + (v1y * v2y)) / (mag1 * mag2);
    final double clamped = dot.clamp(-1.0, 1.0);
    return math.acos(clamped) * (180.0 / math.pi);
  }

  /// Distance from a normalized point to this element's hit area for eraser.
  bool hitTest(AnnotationPoint target, {double tolerance = 0.045}) {
    if (points.isEmpty) return false;
    for (final AnnotationPoint p in points) {
      if (p.distanceTo(target) <= tolerance) return true;
    }
    if (points.length >= 2) {
      for (int i = 0; i < points.length - 1; i++) {
        final double d = _pointToSegmentDistance(
          target,
          points[i],
          points[i + 1],
        );
        if (d <= tolerance) return true;
      }
    }
    if ((tool == AnnotationTool.rectangle || tool == AnnotationTool.circle) &&
        points.length >= 2) {
      final double minX = math.min(points.first.x, points.last.x) - tolerance;
      final double maxX = math.max(points.first.x, points.last.x) + tolerance;
      final double minY = math.min(points.first.y, points.last.y) - tolerance;
      final double maxY = math.max(points.first.y, points.last.y) + tolerance;
      if (target.x >= minX &&
          target.x <= maxX &&
          target.y >= minY &&
          target.y <= maxY) {
        return true;
      }
    }
    return false;
  }

  static double _pointToSegmentDistance(
    AnnotationPoint p,
    AnnotationPoint a,
    AnnotationPoint b,
  ) {
    final double dx = b.x - a.x;
    final double dy = b.y - a.y;
    final double lenSq = (dx * dx) + (dy * dy);
    if (lenSq < 1e-8) return p.distanceTo(a);
    final double t = (((p.x - a.x) * dx) + ((p.y - a.y) * dy)) / lenSq;
    final double clamped = t.clamp(0.0, 1.0);
    return p.distanceTo(
      AnnotationPoint(x: a.x + (clamped * dx), y: a.y + (clamped * dy)),
    );
  }

  factory AnnotationElement.fromJson(Map<String, Object?> json) {
    final List<Object?> rawPts =
        (json['points'] as List<Object?>?) ?? const <Object?>[];
    return AnnotationElement(
      id: (json['id'] as String?) ?? '',
      tool: AnnotationTool.fromValue((json['tool'] as String?) ?? 'pencil'),
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF0F766E,
      strokeWidth: (json['strokeWidth'] as num?)?.toDouble() ?? 3.0,
      points:
          rawPts
              .whereType<Map<String, Object?>>()
              .map(AnnotationPoint.fromJson)
              .toList(),
      label: json['label'] as String?,
      measurementValue: json['measurementValue'] as String?,
      measurementUnit: json['measurementUnit'] as String?,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'tool': tool.value,
    'colorValue': colorValue,
    'strokeWidth': strokeWidth,
    'points': points.map((AnnotationPoint p) => p.toJson()).toList(),
    if (label != null && label!.trim().isNotEmpty) 'label': label!.trim(),
    if (measurementValue != null && measurementValue!.trim().isNotEmpty)
      'measurementValue': measurementValue!.trim(),
    if (measurementUnit != null && measurementUnit!.trim().isNotEmpty)
      'measurementUnit': measurementUnit!.trim(),
  };
}

/// Immutable annotation document with full undo/redo history stack.
class PhotoAnnotationHistory {
  PhotoAnnotationHistory({
    required this.elements,
    List<List<AnnotationElement>>? undoStack,
    List<List<AnnotationElement>>? redoStack,
  }) : undoStack = undoStack ?? const <List<AnnotationElement>>[],
       redoStack = redoStack ?? const <List<AnnotationElement>>[];

  final List<AnnotationElement> elements;
  final List<List<AnnotationElement>> undoStack;
  final List<List<AnnotationElement>> redoStack;

  bool get canUndo => undoStack.isNotEmpty;
  bool get canRedo => redoStack.isNotEmpty;

  factory PhotoAnnotationHistory.fromLayersJson(String rawJson) {
    try {
      final Object? decoded = jsonDecode(rawJson);
      if (decoded is List<Object?>) {
        final List<AnnotationElement> parsed =
            decoded
                .whereType<Map<String, Object?>>()
                .map(AnnotationElement.fromJson)
                .toList();
        return PhotoAnnotationHistory(elements: parsed);
      }
    } catch (_) {
      // Malformed JSON falls back to empty layer list rather than crashing.
    }
    return PhotoAnnotationHistory(elements: const <AnnotationElement>[]);
  }

  String toLayersJson() {
    return jsonEncode(
      elements.map((AnnotationElement e) => e.toJson()).toList(),
    );
  }

  PhotoAnnotationHistory add(AnnotationElement element) {
    return PhotoAnnotationHistory(
      elements: <AnnotationElement>[...elements, element],
      undoStack: <List<AnnotationElement>>[...undoStack, elements],
      redoStack: const <List<AnnotationElement>>[],
    );
  }

  PhotoAnnotationHistory removeById(String elementId) {
    final List<AnnotationElement> updated =
        elements.where((AnnotationElement e) => e.id != elementId).toList();
    if (updated.length == elements.length) return this;
    return PhotoAnnotationHistory(
      elements: updated,
      undoStack: <List<AnnotationElement>>[...undoStack, elements],
      redoStack: const <List<AnnotationElement>>[],
    );
  }

  PhotoAnnotationHistory clearAll() {
    if (elements.isEmpty) return this;
    return PhotoAnnotationHistory(
      elements: const <AnnotationElement>[],
      undoStack: <List<AnnotationElement>>[...undoStack, elements],
      redoStack: const <List<AnnotationElement>>[],
    );
  }

  PhotoAnnotationHistory undo() {
    if (!canUndo) return this;
    final List<AnnotationElement> previous = undoStack.last;
    return PhotoAnnotationHistory(
      elements: previous,
      undoStack: undoStack.sublist(0, undoStack.length - 1),
      redoStack: <List<AnnotationElement>>[...redoStack, elements],
    );
  }

  PhotoAnnotationHistory redo() {
    if (!canRedo) return this;
    final List<AnnotationElement> next = redoStack.last;
    return PhotoAnnotationHistory(
      elements: next,
      undoStack: <List<AnnotationElement>>[...undoStack, elements],
      redoStack: redoStack.sublist(0, redoStack.length - 1),
    );
  }
}

/// Input payload for registering a captured/imported clinical photograph.
class NewPhotoInput {
  const NewPhotoInput({
    required this.patientId,
    required this.caseId,
    required this.category,
    required this.localPath,
    required this.sha256Checksum,
    this.visitId,
    this.anatomicalRegion,
    this.laterality,
    this.mimeType = 'image/jpeg',
    this.widthPx,
    this.heightPx,
    this.consentId,
  });

  final String patientId;
  final String caseId;
  final String? visitId;
  final PhotoCategory category;
  final String? anatomicalRegion;
  final String? laterality;
  final String localPath;
  final String sha256Checksum;
  final String mimeType;
  final int? widthPx;
  final int? heightPx;
  final String? consentId;
}
