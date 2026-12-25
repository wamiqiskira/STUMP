import 'dart:convert';

import '../../../core/constants/clinical_constants.dart';

/// Anatomical diagram families modeled after Ottobock clinical measurement sheets.
enum DiagramFamily {
  bkProsthetic(
    'bk_prosthetic',
    'Below knee (BK)',
    'Below knee circumferential (affected side)',
    'Below knee longitudinal (sound vs affected)',
    'MPT',
    'Ischium / trochanter to floor',
    'MPT / knee joint to floor',
    'Ischium to distal end',
    'MPT to distal end',
  ),
  akProsthetic(
    'ak_prosthetic',
    'Above knee (AK)',
    'Above knee circumferential (affected side)',
    'Above knee longitudinal (sound vs affected)',
    'Ischial level',
    'Ischial tuberosity to floor',
    'Knee joint center to floor',
    'Ischial tuberosity to distal end',
    'Greater trochanter to distal end',
  ),
  upperLimbProsthetic(
    'upper_limb_prosthetic',
    'Upper limb (BE/AE)',
    'Upper limb circumferential (affected side)',
    'Upper limb longitudinal (sound vs affected)',
    'Epicondyle / Axilla',
    'Acromion to fingertip (sound)',
    'Elbow / olecranon to wrist (sound)',
    'Acromion to distal end (affected)',
    'Olecranon / epicondyle to distal end',
  ),
  lowerLimbOrthotic(
    'lower_limb_orthotic',
    'AFO / KAFO / Leg',
    'Lower limb orthotic circumferences',
    'Lower limb longitudinal heights',
    'Ankle / Malleoli',
    'Ischial / thigh top to heel',
    'Fibular head to heel',
    'Affected leg total height',
    'Affected knee to heel',
  ),
  spinalOrthotic(
    'spinal_orthotic',
    'Spine / Trunk',
    'Trunk circumferential levels',
    'Trunk longitudinal heights',
    'Iliac crest',
    'Sternal notch to pubis',
    'Axilla to iliac crest',
    'C7 to sacrum (posterior)',
    'Scapula to trochanter',
  );

  const DiagramFamily(
    this.value,
    this.shortLabel,
    this.circumferentialTitle,
    this.longitudinalTitle,
    this.originLandmarkLabel,
    this.soundOuterLabel,
    this.soundInnerLabel,
    this.affectedOuterLabel,
    this.affectedInnerLabel,
  );

  final String value;
  final String shortLabel;
  final String circumferentialTitle;
  final String longitudinalTitle;
  final String originLandmarkLabel;
  final String soundOuterLabel;
  final String soundInnerLabel;
  final String affectedOuterLabel;
  final String affectedInnerLabel;

  /// Automatically selects the best diagram sheet from case metadata.
  static DiagramFamily fromCase({
    required String domain,
    required String anatomicalRegion,
    String? deviceName,
  }) {
    final String dev = (deviceName ?? '').toLowerCase();
    if (anatomicalRegion == 'spine_trunk' ||
        dev.contains('tlso') ||
        dev.contains('lso') ||
        dev.contains('scoliosis') ||
        dev.contains('boston') ||
        dev.contains('milwaukee') ||
        dev.contains('jewett')) {
      return DiagramFamily.spinalOrthotic;
    }
    if (anatomicalRegion == 'upper_limb' ||
        dev.contains('transradial') ||
        dev.contains('below elbow') ||
        dev.contains('transhumeral') ||
        dev.contains('above elbow') ||
        dev.contains('shoulder') ||
        dev.contains('wrist') ||
        dev.contains('hand')) {
      return DiagramFamily.upperLimbProsthetic;
    }
    if (domain == 'orthotics') {
      return DiagramFamily.lowerLimbOrthotic;
    }
    if (dev.contains('transfemoral') ||
        dev.contains('above knee') ||
        dev.contains('(ak)') ||
        dev.contains('hip disartic')) {
      return DiagramFamily.akProsthetic;
    }
    return DiagramFamily.bkProsthetic;
  }

  /// AP / ML calliper diameter fields displayed directly beneath longitudinal view.
  List<DiagramDiameterSpec> get diameterSpecs => switch (this) {
    DiagramFamily.bkProsthetic => const <DiagramDiameterSpec>[
      DiagramDiameterSpec(
        code: 'bk_ml_knee',
        label: 'ML at knee (MPT)',
        type: MeasurementType.mlDiameter,
        method: MeasurementMethod.slidingCalliper,
      ),
      DiagramDiameterSpec(
        code: 'bk_ap_mpt',
        label: 'AP at MPT',
        type: MeasurementType.apDiameter,
        method: MeasurementMethod.spreadingCalliper,
      ),
      DiagramDiameterSpec(
        code: 'bk_ml_dist',
        label: 'Distal ML',
        type: MeasurementType.mlDiameter,
        method: MeasurementMethod.slidingCalliper,
      ),
    ],
    DiagramFamily.akProsthetic => const <DiagramDiameterSpec>[
      DiagramDiameterSpec(
        code: 'ak_ml_prox',
        label: 'Proximal ML',
        type: MeasurementType.mlDiameter,
        method: MeasurementMethod.slidingCalliper,
      ),
      DiagramDiameterSpec(
        code: 'ak_ap_isch',
        label: 'AP at ischium',
        type: MeasurementType.apDiameter,
        method: MeasurementMethod.spreadingCalliper,
      ),
      DiagramDiameterSpec(
        code: 'ak_ml_dist',
        label: 'Distal ML',
        type: MeasurementType.mlDiameter,
        method: MeasurementMethod.slidingCalliper,
      ),
    ],
    DiagramFamily.upperLimbProsthetic => const <DiagramDiameterSpec>[
      DiagramDiameterSpec(
        code: 'ul_ml_prox',
        label: 'Proximal ML',
        type: MeasurementType.mlDiameter,
        method: MeasurementMethod.slidingCalliper,
      ),
      DiagramDiameterSpec(
        code: 'ul_ap_prox',
        label: 'Proximal AP',
        type: MeasurementType.apDiameter,
        method: MeasurementMethod.spreadingCalliper,
      ),
      DiagramDiameterSpec(
        code: 'ul_ml_elbow',
        label: 'Epicondyle ML',
        type: MeasurementType.mlDiameter,
        method: MeasurementMethod.slidingCalliper,
      ),
    ],
    DiagramFamily.lowerLimbOrthotic => const <DiagramDiameterSpec>[
      DiagramDiameterSpec(
        code: 'll_ml_ankle',
        label: 'Ankle ML (malleoli)',
        type: MeasurementType.mlDiameter,
        method: MeasurementMethod.slidingCalliper,
      ),
      DiagramDiameterSpec(
        code: 'll_ml_knee',
        label: 'Knee ML',
        type: MeasurementType.mlDiameter,
        method: MeasurementMethod.slidingCalliper,
      ),
      DiagramDiameterSpec(
        code: 'll_foot_len',
        label: 'Foot length',
        type: MeasurementType.linearLength,
        method: MeasurementMethod.measuringTape,
      ),
    ],
    DiagramFamily.spinalOrthotic => const <DiagramDiameterSpec>[
      DiagramDiameterSpec(
        code: 'sp_ml_axilla',
        label: 'Axilla ML',
        type: MeasurementType.mlDiameter,
        method: MeasurementMethod.anthropometer,
      ),
      DiagramDiameterSpec(
        code: 'sp_ap_chest',
        label: 'Chest AP',
        type: MeasurementType.apDiameter,
        method: MeasurementMethod.anthropometer,
      ),
      DiagramDiameterSpec(
        code: 'sp_ml_pelvis',
        label: 'Trochanter ML',
        type: MeasurementType.mlDiameter,
        method: MeasurementMethod.anthropometer,
      ),
    ],
  };
}

/// Configurable spacing between circumferential wireframe stations.
enum StationStepPreset {
  oneInch('1 in', 1.0, 'in', '"'),
  twoCm('2 cm', 2.0, 'cm', ' cm'),
  twoPointFiveCm('2.5 cm', 2.5, 'cm', ' cm');

  const StationStepPreset(this.label, this.stepValue, this.unit, this.suffix);
  final String label;
  final double stepValue;
  final String unit;
  final String suffix;
}

/// Single circumferential measurement station along the wireframe diagram.
class CircumferenceStationSpec {
  const CircumferenceStationSpec({
    required this.index,
    required this.offsetLabel,
    required this.measurementName,
    required this.normalizedX,
    this.isOrigin = false,
  });

  final int index;
  final String offsetLabel;
  final String measurementName;

  /// Position along the horizontal limb wireframe from proximal (0) to distal (1).
  final double normalizedX;
  final bool isOrigin;
}

/// Generates evenly spaced circumferential stations (default: 7 levels every 1 inch).
List<CircumferenceStationSpec> buildCircumferenceStations({
  required DiagramFamily family,
  required StationStepPreset step,
  int count = 7,
}) {
  final int safeCount = count.clamp(4, 12);
  return List<CircumferenceStationSpec>.generate(safeCount, (int i) {
    final double dist = i * step.stepValue;
    final String formatted =
        dist == dist.roundToDouble()
            ? dist.toInt().toString()
            : dist.toStringAsFixed(1);
    final String offsetLabel =
        i == 0
            ? '0${step.suffix} (${family.originLandmarkLabel})'
            : '$formatted${step.suffix}';
    final String shortTag =
        i == 0 ? '0${step.suffix}' : '$formatted${step.suffix}';
    // Place stations right-to-left (proximal on right, distal on left) like Ottobock BK sheet!
    final double t = safeCount == 1 ? 0.5 : i / (safeCount - 1);
    final double normalizedX = 0.88 - (t * 0.78);
    return CircumferenceStationSpec(
      index: i,
      offsetLabel: shortTag,
      measurementName: '${family.shortLabel} Circ @ $offsetLabel',
      normalizedX: normalizedX,
      isOrigin: i == 0,
    );
  });
}

/// Spec for a single AP/ML calliper diameter pill input.
class DiagramDiameterSpec {
  const DiagramDiameterSpec({
    required this.code,
    required this.label,
    required this.type,
    required this.method,
  });

  final String code;
  final String label;
  final MeasurementType type;
  final MeasurementMethod method;
}

/// Background outline options for the clinic paper sketchpad.
enum SketchBackgroundTemplate {
  blank('blank', 'Blank paper'),
  bkLimb('bk_limb', 'BK limb outline'),
  akLimb('ak_limb', 'AK limb outline'),
  lowerLimbBilateral('ll_bilateral', 'Sound vs affected'),
  afoFoot('afo_foot', 'AFO / foot'),
  upperLimb('upper_limb', 'Upper limb'),
  spine('spine', 'Spine / trunk');

  const SketchBackgroundTemplate(this.value, this.label);
  final String value;
  final String label;

  static SketchBackgroundTemplate fromValue(String raw) {
    return SketchBackgroundTemplate.values.firstWhere(
      (t) => t.value == raw,
      orElse: () => SketchBackgroundTemplate.bkLimb,
    );
  }
}

/// Freehand drawing tools matching quick paper clinic diagramming.
enum SketchTool {
  pen('pen', 'Pen'),
  dimensionLine('dimension_line', 'Length arrow'),
  circumferenceRing('circumference_ring', 'Circ. ring'),
  labelPin('label_pin', 'Label'),
  eraser('eraser', 'Eraser');

  const SketchTool(this.value, this.label);
  final String value;
  final String label;
}

/// Single normalized `[0, 1]` stroke or marker inside a clinic sketch.
class SketchStroke {
  const SketchStroke({
    required this.id,
    required this.tool,
    required this.colorValue,
    required this.strokeWidth,
    required this.points,
    this.text,
  });

  final String id;
  final String tool;
  final int colorValue;
  final double strokeWidth;
  final List<List<double>> points; // [[x, y], ...] normalized [0..1]
  final String? text;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'tool': tool,
    'colorValue': colorValue,
    'strokeWidth': strokeWidth,
    'points': points,
    if (text != null && text!.isNotEmpty) 'text': text,
  };

  factory SketchStroke.fromJson(Map<String, Object?> json) {
    final List<Object?> rawPts =
        (json['points'] as List<Object?>?) ?? const <Object?>[];
    return SketchStroke(
      id: (json['id'] as String?) ?? '',
      tool: (json['tool'] as String?) ?? 'pen',
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF0F172A,
      strokeWidth: (json['strokeWidth'] as num?)?.toDouble() ?? 2.4,
      points:
          rawPts
              .whereType<List<Object?>>()
              .map(
                (List<Object?> pair) => <double>[
                  (pair.isNotEmpty ? (pair[0] as num).toDouble() : 0.0),
                  (pair.length > 1 ? (pair[1] as num).toDouble() : 0.0),
                ],
              )
              .toList(),
      text: json['text'] as String?,
    );
  }
}

/// Separate clinic paper diagram pages matching real clinical paper sketching:
/// longitudinal, sound side, circumference, and free socket notes.
enum SketchSheetTab {
  circumference(
    'circumference',
    'Circumference',
    SketchBackgroundTemplate.bkLimb,
  ),
  longitudinal(
    'longitudinal',
    'Longitudinal',
    SketchBackgroundTemplate.lowerLimbBilateral,
  ),
  soundSide(
    'sound_side',
    'Sound side',
    SketchBackgroundTemplate.lowerLimbBilateral,
  ),
  freeSocket('free_socket', 'Free / socket', SketchBackgroundTemplate.blank);

  const SketchSheetTab(this.id, this.label, this.defaultTemplate);
  final String id;
  final String label;
  final SketchBackgroundTemplate defaultTemplate;

  static SketchSheetTab fromId(String raw) {
    return SketchSheetTab.values.firstWhere(
      (t) => t.id == raw,
      orElse: () => SketchSheetTab.circumference,
    );
  }
}

/// One page inside a multi-sheet rough clinical diagram notebook.
class ClinicalSketchSheet {
  const ClinicalSketchSheet({
    required this.sheetId,
    required this.label,
    required this.template,
    required this.strokes,
  });

  final String sheetId;
  final String label;
  final SketchBackgroundTemplate template;
  final List<SketchStroke> strokes;

  Map<String, Object?> toJson() => <String, Object?>{
    'sheetId': sheetId,
    'label': label,
    'template': template.value,
    'strokes': strokes.map((s) => s.toJson()).toList(),
  };

  factory ClinicalSketchSheet.fromJson(Map<String, Object?> json) {
    final String id = (json['sheetId'] as String?) ?? 'circumference';
    final SketchSheetTab tab = SketchSheetTab.fromId(id);
    final List<Object?> rawStrokes =
        (json['strokes'] as List<Object?>?) ?? const <Object?>[];
    return ClinicalSketchSheet(
      sheetId: id,
      label: (json['label'] as String?) ?? tab.label,
      template: SketchBackgroundTemplate.fromValue(
        (json['template'] as String?) ?? tab.defaultTemplate.value,
      ),
      strokes:
          rawStrokes
              .whereType<Map<String, Object?>>()
              .map(SketchStroke.fromJson)
              .toList(),
    );
  }
}

/// Serializable document persisted into `anatomical_annotations` (`clinical_sketch`).
///
/// Supports both legacy single-sheet payloads (`template` + `strokes`) and
/// multi-sheet clinic notebooks (`sheets`: Circumference, Longitudinal, Sound side,
/// Free / socket) seamlessly.
class ClinicalSketchDoc {
  const ClinicalSketchDoc({
    required this.template,
    required this.strokes,
    this.title = 'Clinic rough diagram',
    this.sheets = const <ClinicalSketchSheet>[],
  });

  final SketchBackgroundTemplate template;
  final List<SketchStroke> strokes;
  final String title;
  final List<ClinicalSketchSheet> sheets;

  /// Total stroke/pin mark count across all notebook sheets.
  int get totalMarkCount {
    if (sheets.isNotEmpty) {
      int sum = 0;
      for (final ClinicalSketchSheet sh in sheets) {
        sum += sh.strokes.length;
      }
      return sum;
    }
    return strokes.length;
  }

  /// Returns every non-empty sheet for PDF export or summary previews.
  List<ClinicalSketchSheet> get nonEmptySheets {
    if (sheets.isNotEmpty) {
      return sheets.where((s) => s.strokes.isNotEmpty).toList();
    }
    if (strokes.isEmpty) return const <ClinicalSketchSheet>[];
    return <ClinicalSketchSheet>[
      ClinicalSketchSheet(
        sheetId: 'circumference',
        label: title,
        template: template,
        strokes: strokes,
      ),
    ];
  }

  /// Resolves the strokes & template for a given [tab].
  ClinicalSketchSheet sheetFor(SketchSheetTab tab) {
    for (final ClinicalSketchSheet sh in sheets) {
      if (sh.sheetId == tab.id) return sh;
    }
    if (sheets.isEmpty && tab == SketchSheetTab.circumference) {
      return ClinicalSketchSheet(
        sheetId: tab.id,
        label: tab.label,
        template: template,
        strokes: strokes,
      );
    }
    return ClinicalSketchSheet(
      sheetId: tab.id,
      label: tab.label,
      template: tab.defaultTemplate,
      strokes: const <SketchStroke>[],
    );
  }

  String toJsonString() => jsonEncode(<String, Object?>{
    'template': template.value,
    'title': title,
    'strokes': strokes.map((s) => s.toJson()).toList(),
    if (sheets.isNotEmpty) 'sheets': sheets.map((s) => s.toJson()).toList(),
  });

  factory ClinicalSketchDoc.fromJsonString(String raw) {
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, Object?>) {
        final List<Object?> rawStrokes =
            (decoded['strokes'] as List<Object?>?) ?? const <Object?>[];
        final List<Object?> rawSheets =
            (decoded['sheets'] as List<Object?>?) ?? const <Object?>[];
        return ClinicalSketchDoc(
          template: SketchBackgroundTemplate.fromValue(
            (decoded['template'] as String?) ?? 'bk_limb',
          ),
          title: (decoded['title'] as String?) ?? 'Clinic rough diagram',
          strokes:
              rawStrokes
                  .whereType<Map<String, Object?>>()
                  .map(SketchStroke.fromJson)
                  .toList(),
          sheets:
              rawSheets
                  .whereType<Map<String, Object?>>()
                  .map(ClinicalSketchSheet.fromJson)
                  .toList(),
        );
      }
    } catch (_) {
      // Safe fallback for malformed JSON
    }
    return const ClinicalSketchDoc(
      template: SketchBackgroundTemplate.bkLimb,
      strokes: <SketchStroke>[],
    );
  }
}
