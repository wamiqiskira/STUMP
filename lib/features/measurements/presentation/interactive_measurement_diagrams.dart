import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/constants/clinical_constants.dart';
import '../../../core/utilities/unit_converter.dart';
import '../../../core/widgets/clinical_card.dart';
import '../../../shared/themes/app_colors.dart';
import '../../../shared/themes/app_typography.dart';
import '../domain/anatomical_diagram_models.dart';
import 'ottobock_diagram_painter.dart';

/// Callback emitting a single measurement change from any Ottobock diagram pill.
typedef DiagramValueChanged =
    void Function({
      required String measurementName,
      required MeasurementType measurementType,
      required MeasurementMethod measurementMethod,
      required String side,
      required String unit,
      required double? numericValue,
    });

/// Full interactive Ottobock-style measurement sheet:
/// 1) Circumferential wireframe levels (every 1 inch, pixel-aligned callout pills)
/// 2) Longitudinal Sound vs Affected bilateral brackets + live auto-deltas
/// 3) AP / ML calliper diameter pill row
class InteractiveMeasurementDiagrams extends StatefulWidget {
  const InteractiveMeasurementDiagrams({
    super.key,
    required this.family,
    required this.laterality,
    required this.valuesByKey,
    required this.onFamilyChanged,
    required this.onValueChanged,
    this.readOnly = false,
  });

  final DiagramFamily family;
  final String laterality; // right | left | bilateral
  final Map<String, double> valuesByKey;
  final ValueChanged<DiagramFamily> onFamilyChanged;
  final DiagramValueChanged onValueChanged;
  final bool readOnly;

  @override
  State<InteractiveMeasurementDiagrams> createState() =>
      _InteractiveMeasurementDiagramsState();
}

class _InteractiveMeasurementDiagramsState
    extends State<InteractiveMeasurementDiagrams> {
  String _unit = 'in'; // Default inches for 1-inch station familiarity
  StationStepPreset _stepPreset = StationStepPreset.oneInch;
  int _stationCount = 7;
  String _activeSide = 'right';
  int? _activeCircIndex;
  int? _activeLongIndex;

  final Map<String, TextEditingController> _controllers =
      <String, TextEditingController>{};
  final Map<String, FocusNode> _focusNodes = <String, FocusNode>{};

  @override
  void initState() {
    super.initState();
    _syncActiveSideFromCase();
  }

  @override
  void didUpdateWidget(covariant InteractiveMeasurementDiagrams oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.laterality != widget.laterality) {
      _syncActiveSideFromCase();
    }
    if (oldWidget.valuesByKey != widget.valuesByKey) {
      _refreshControllersFromMap();
    }
  }

  void _syncActiveSideFromCase() {
    _activeSide = widget.laterality == 'left' ? 'left' : 'right';
  }

  @override
  void dispose() {
    for (final TextEditingController c in _controllers.values) {
      c.dispose();
    }
    for (final FocusNode f in _focusNodes.values) {
      f.dispose();
    }
    super.dispose();
  }

  FocusNode _focusFor(String name, String side) {
    final String k = _keyFor(name, side);
    return _focusNodes.putIfAbsent(k, FocusNode.new);
  }

  void _handleCircCanvasTap(
    Offset localPos,
    double canvasWidth,
    List<CircumferenceStationSpec> stations,
    bool isLeft,
  ) {
    CircumferenceStationSpec? closest;
    double bestDist = double.infinity;
    for (final CircumferenceStationSpec st in stations) {
      final double sx =
          OttobockCircumferentialPainter.screenXFraction(
            st,
            isLeftSide: isLeft,
          ) *
          canvasWidth;
      final double dist = (localPos.dx - sx).abs();
      if (dist < bestDist) {
        bestDist = dist;
        closest = st;
      }
    }
    if (closest != null && bestDist < 44) {
      setState(() => _activeCircIndex = closest!.index);
      _focusFor(closest.measurementName, _activeSide).requestFocus();
    }
  }

  String _keyFor(String name, String side) => '${side.toLowerCase()}::$name';

  TextEditingController _ctrlFor(String name, String side) {
    final String k = _keyFor(name, side);
    return _controllers.putIfAbsent(k, () {
      final double? mmVal = widget.valuesByKey[k];
      final String initial =
          mmVal == null
              ? ''
              : UnitConverter.formatValue(
                UnitConverter.convert(
                  value: mmVal,
                  fromUnit: 'mm',
                  toUnit: _unit,
                ),
              );
      return TextEditingController(text: initial);
    });
  }

  void _refreshControllersFromMap() {
    for (final MapEntry<String, TextEditingController> e
        in _controllers.entries) {
      final double? mmVal = widget.valuesByKey[e.key];
      final String desired =
          mmVal == null
              ? ''
              : UnitConverter.formatValue(
                UnitConverter.convert(
                  value: mmVal,
                  fromUnit: 'mm',
                  toUnit: _unit,
                ),
              );
      if (e.value.text != desired) {
        e.value.text = desired;
      }
    }
  }

  void _switchUnit(String nextUnit) {
    if (nextUnit == _unit) return;
    setState(() {
      _unit = nextUnit;
      _refreshControllersFromMap();
    });
  }

  void _emitValue({
    required String measurementName,
    required MeasurementType type,
    required MeasurementMethod method,
    required String side,
    required String rawText,
  }) {
    final String cleaned = rawText.trim();
    final double? parsed = cleaned.isEmpty ? null : double.tryParse(cleaned);
    widget.onValueChanged(
      measurementName: measurementName,
      measurementType: type,
      measurementMethod: method,
      side: side,
      unit: _unit,
      numericValue: parsed,
    );
  }

  /// Builds live clinical comparison pills when both Sound & Affected values exist.
  List<String> _buildLiveDeltas(
    List<({int idx, String label, String side})> longSpecs,
    List<CircumferenceStationSpec> stations,
  ) {
    final List<String> notes = <String>[];
    final double? soundOuter =
        widget.valuesByKey[_keyFor(longSpecs[0].label, longSpecs[0].side)];
    final double? affOuter =
        widget.valuesByKey[_keyFor(longSpecs[2].label, longSpecs[2].side)];
    if (soundOuter != null && affOuter != null && soundOuter > 0) {
      final double diffDisp = UnitConverter.convert(
        value: (soundOuter - affOuter).abs(),
        fromUnit: 'mm',
        toUnit: _unit,
      );
      final double ratio = ((affOuter / soundOuter) * 100).clamp(0, 200);
      notes.add(
        'Outer height Δ: ${UnitConverter.formatValue(diffDisp)} $_unit (${ratio.toStringAsFixed(0)}% of sound)',
      );
    }

    final double? soundInner =
        widget.valuesByKey[_keyFor(longSpecs[1].label, longSpecs[1].side)];
    final double? affInner =
        widget.valuesByKey[_keyFor(longSpecs[3].label, longSpecs[3].side)];
    if (soundInner != null && affInner != null && soundInner > 0) {
      final double diffDisp = UnitConverter.convert(
        value: (soundInner - affInner).abs(),
        fromUnit: 'mm',
        toUnit: _unit,
      );
      final double pct = ((affInner / soundInner) * 100).clamp(0, 200);
      notes.add(
        'Segment Δ: ${UnitConverter.formatValue(diffDisp)} $_unit (${pct.toStringAsFixed(0)}% length)',
      );
    }

    // Taper check between proximal (0") and most distal entered circumference
    final List<double> enteredCircMm = <double>[
      for (final CircumferenceStationSpec st in stations)
        if (widget.valuesByKey[_keyFor(st.measurementName, _activeSide)] !=
            null)
          widget.valuesByKey[_keyFor(st.measurementName, _activeSide)]!,
    ];
    if (enteredCircMm.length >= 2) {
      final double taperMm = enteredCircMm.first - enteredCircMm.last;
      final double taperDisp = UnitConverter.convert(
        value: taperMm.abs(),
        fromUnit: 'mm',
        toUnit: _unit,
      );
      notes.add(
        taperMm >= 0
            ? 'Prox -> Dist taper: -${UnitConverter.formatValue(taperDisp)} $_unit'
            : 'Bulbous flare: +${UnitConverter.formatValue(taperDisp)} $_unit',
      );
    }
    return notes;
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final bool isLeft = _activeSide == 'left';
    final List<CircumferenceStationSpec> stations = buildCircumferenceStations(
      family: widget.family,
      step: _stepPreset,
      count: _stationCount,
    );

    final Set<int> filledCirc = <int>{
      for (final CircumferenceStationSpec s in stations)
        if (widget.valuesByKey.containsKey(
          _keyFor(s.measurementName, _activeSide),
        ))
          s.index,
    };

    final List<({int idx, String label, String side})> longSpecs =
        <({int idx, String label, String side})>[
          (
            idx: 0,
            label: widget.family.soundOuterLabel,
            side: isLeft ? 'right' : 'left',
          ),
          (
            idx: 1,
            label: widget.family.soundInnerLabel,
            side: isLeft ? 'right' : 'left',
          ),
          (idx: 2, label: widget.family.affectedOuterLabel, side: _activeSide),
          (idx: 3, label: widget.family.affectedInnerLabel, side: _activeSide),
        ];

    final Set<int> filledLong = <int>{
      for (final spec in longSpecs)
        if (widget.valuesByKey.containsKey(_keyFor(spec.label, spec.side)))
          spec.idx,
    };

    final List<String> liveDeltas = _buildLiveDeltas(longSpecs, stations);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Compact diagram control ribbon: family, unit, step spacing, and side
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children:
                DiagramFamily.values
                    .map(
                      (DiagramFamily fam) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(fam.shortLabel),
                          selected: widget.family == fam,
                          onSelected: (_) => widget.onFamilyChanged(fam),
                        ),
                      ),
                    )
                    .toList(),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            SegmentedButton<String>(
              segments: const <ButtonSegment<String>>[
                ButtonSegment(value: 'in', label: Text('in')),
                ButtonSegment(value: 'cm', label: Text('cm')),
                ButtonSegment(value: 'mm', label: Text('mm')),
              ],
              selected: <String>{_unit},
              onSelectionChanged: (Set<String> s) => _switchUnit(s.first),
            ),
            SegmentedButton<StationStepPreset>(
              segments:
                  StationStepPreset.values
                      .map(
                        (StationStepPreset p) =>
                            ButtonSegment(value: p, label: Text(p.label)),
                      )
                      .toList(),
              selected: <StationStepPreset>{_stepPreset},
              onSelectionChanged:
                  (Set<StationStepPreset> s) =>
                      setState(() => _stepPreset = s.first),
            ),
            if (widget.laterality == 'bilateral')
              SegmentedButton<String>(
                segments: const <ButtonSegment<String>>[
                  ButtonSegment(value: 'right', label: Text('Right affected')),
                  ButtonSegment(value: 'left', label: Text('Left affected')),
                ],
                selected: <String>{_activeSide},
                onSelectionChanged:
                    (Set<String> s) => setState(() => _activeSide = s.first),
              ),
          ],
        ),
        const SizedBox(height: 14),

        // 1. Ottobock-style Circumferential Wireframe Sheet with pixel-aligned callout pills
        ClinicalCard(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    widget.family.circumferentialTitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      TextButton.icon(
                        onPressed:
                            _stationCount > 4
                                ? () => setState(() => _stationCount--)
                                : null,
                        icon: const Icon(Icons.remove_circle_outline, size: 16),
                        label: const Text('Level'),
                      ),
                      TextButton.icon(
                        onPressed:
                            _stationCount < 12
                                ? () => setState(() => _stationCount++)
                                : null,
                        icon: const Icon(Icons.add_circle_outline, size: 16),
                        label: const Text('Level'),
                      ),
                    ],
                  ),
                ],
              ),
              Text(
                '${_activeSide == 'left' ? 'Left' : 'Right'} side • ${filledCirc.length}/$_stationCount filled • spaced ${_stepPreset.label} apart • $_unit (saved in mm)',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFeatures: AppTypography.tabularFigures,
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints c) {
                  // Ensure at least 78dp per callout station so pills never overlap;
                  // scrolls smoothly horizontally on narrow phones just like an Ottobock chart!
                  final double minWidth = math.max(
                    c.maxWidth,
                    stations.length * 78.0 + 36.0,
                  );
                  const double pillW = 66.0;
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: minWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          RepaintBoundary(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapUp:
                                  (TapUpDetails d) => _handleCircCanvasTap(
                                    d.localPosition,
                                    minWidth,
                                    stations,
                                    isLeft,
                                  ),
                              child: SizedBox(
                                width: minWidth,
                                height: 196,
                                child: CustomPaint(
                                  key: const ValueKey<String>(
                                    'ottobock_circ_canvas',
                                  ),
                                  painter: OttobockCircumferentialPainter(
                                    family: widget.family,
                                    stations: stations,
                                    activeIndex: _activeCircIndex,
                                    filledIndices: filledCirc,
                                    isLeftSide: isLeft,
                                    isDark: isDark,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          // Every rounded grey pill is positioned directly beneath its vertical stem!
                          SizedBox(
                            height: 60,
                            width: minWidth,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children:
                                  stations.map((CircumferenceStationSpec st) {
                                    final double xFrac =
                                        OttobockCircumferentialPainter.screenXFraction(
                                          st,
                                          isLeftSide: isLeft,
                                        );
                                    final double left = (xFrac * minWidth -
                                            pillW / 2)
                                        .clamp(0.0, minWidth - pillW);
                                    final bool active =
                                        _activeCircIndex == st.index;
                                    final bool filled = filledCirc.contains(
                                      st.index,
                                    );
                                    return Positioned(
                                      left: left,
                                      top: 0,
                                      width: pillW,
                                      child: _DiagramPillInput(
                                        key: ValueKey<String>(
                                          'circ_pill_${st.index}',
                                        ),
                                        label: st.offsetLabel,
                                        unit: _unit,
                                        width: pillW,
                                        controller: _ctrlFor(
                                          st.measurementName,
                                          _activeSide,
                                        ),
                                        focusNode: _focusFor(
                                          st.measurementName,
                                          _activeSide,
                                        ),
                                        isActive: active,
                                        isFilled: filled,
                                        readOnly: widget.readOnly,
                                        onFocusChange: (bool focused) {
                                          setState(
                                            () =>
                                                _activeCircIndex =
                                                    focused ? st.index : null,
                                          );
                                        },
                                        onChanged:
                                            (String v) => _emitValue(
                                              measurementName:
                                                  st.measurementName,
                                              type:
                                                  MeasurementType.circumference,
                                              method:
                                                  MeasurementMethod
                                                      .measuringTape,
                                              side: _activeSide,
                                              rawText: v,
                                            ),
                                      ),
                                    );
                                  }).toList(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              if (minScrollHintVisible(context, stations.length))
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: <Widget>[
                      Icon(
                        Icons.swipe_outlined,
                        size: 14,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Swipe horizontally to reach all 1-inch levels',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 11,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. Ottobock-style Longitudinal Sound vs Affected Sheet + Live Deltas
        ClinicalCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                widget.family.longitudinalTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Enter Sound and Affected vertical heights directly beside the brackets ($_unit).',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints c) {
                  final bool sideBySide = c.maxWidth >= 560;
                  final Widget diagram = RepaintBoundary(
                    child: SizedBox(
                      width: double.infinity,
                      height: 276,
                      child: CustomPaint(
                        key: const ValueKey<String>('ottobock_long_canvas'),
                        size: const Size(double.infinity, 276),
                        painter: OttobockLongitudinalPainter(
                          family: widget.family,
                          isLeftAffected: isLeft,
                          activeFieldIndex: _activeLongIndex,
                          filledIndices: filledLong,
                          isDark: isDark,
                        ),
                      ),
                    ),
                  );
                  final Widget inputs = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children:
                        longSpecs.map((spec) {
                          final bool active = _activeLongIndex == spec.idx;
                          final bool filled = filledLong.contains(spec.idx);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _LabeledPillRow(
                              key: ValueKey<String>('long_pill_${spec.idx}'),
                              label: spec.label,
                              sideTag:
                                  spec.idx < 2
                                      ? 'Sound (${spec.side[0].toUpperCase()})'
                                      : 'Affected (${spec.side[0].toUpperCase()})',
                              unit: _unit,
                              controller: _ctrlFor(spec.label, spec.side),
                              isActive: active,
                              isFilled: filled,
                              readOnly: widget.readOnly,
                              onFocusChange: (bool f) {
                                setState(
                                  () => _activeLongIndex = f ? spec.idx : null,
                                );
                              },
                              onChanged:
                                  (String v) => _emitValue(
                                    measurementName: spec.label,
                                    type: MeasurementType.landmarkToLandmark,
                                    method: MeasurementMethod.measuringTape,
                                    side: spec.side,
                                    rawText: v,
                                  ),
                            ),
                          );
                        }).toList(),
                  );

                  if (sideBySide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        Expanded(flex: 5, child: diagram),
                        const SizedBox(width: 16),
                        Expanded(flex: 5, child: inputs),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      diagram,
                      const SizedBox(height: 12),
                      inputs,
                    ],
                  );
                },
              ),
              if (liveDeltas.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children:
                      liveDeltas
                          .map(
                            (String note) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                note,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: AppTypography.tabularFigures,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                ),
              ],
              const Divider(height: 24),
              Text(
                'Calliper diameters (AP / ML)',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children:
                    widget.family.diameterSpecs.map((DiagramDiameterSpec spec) {
                      final bool filled = widget.valuesByKey.containsKey(
                        _keyFor(spec.label, _activeSide),
                      );
                      return _DiagramPillInput(
                        key: ValueKey<String>('diam_pill_${spec.code}'),
                        label: spec.label,
                        unit: _unit,
                        width: 132,
                        controller: _ctrlFor(spec.label, _activeSide),
                        isActive: false,
                        isFilled: filled,
                        readOnly: widget.readOnly,
                        onFocusChange: (_) {},
                        onChanged:
                            (String v) => _emitValue(
                              measurementName: spec.label,
                              type: spec.type,
                              method: spec.method,
                              side: _activeSide,
                              rawText: v,
                            ),
                      );
                    }).toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  bool minScrollHintVisible(BuildContext context, int stationCount) {
    final double w = MediaQuery.sizeOf(context).width;
    return w < stationCount * 78.0 + 70.0;
  }
}

class _DiagramPillInput extends StatelessWidget {
  const _DiagramPillInput({
    super.key,
    required this.label,
    required this.unit,
    required this.controller,
    required this.isActive,
    required this.isFilled,
    required this.readOnly,
    required this.onFocusChange,
    required this.onChanged,
    this.focusNode,
    this.width = 66,
  });

  final String label;
  final String unit;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final bool isActive;
  final bool isFilled;
  final bool readOnly;
  final ValueChanged<bool> onFocusChange;
  final ValueChanged<String> onChanged;
  final double width;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final Color bg =
        isActive || isFilled
            ? (isDark
                ? AppColors.primaryDark.withValues(alpha: 0.22)
                : const Color(0xFFF0FDFA))
            : (isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0));
    final Color border =
        isActive
            ? theme.colorScheme.primary
            : isFilled
            ? theme.colorScheme.primary.withValues(alpha: 0.55)
            : Colors.transparent;

    return SizedBox(
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
              fontSize: 11,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          Focus(
            onFocusChange: onFocusChange,
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              readOnly: readOnly,
              textInputAction: TextInputAction.next,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: AppTypography.tabularFigures,
              ),
              onChanged: onChanged,
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: bg,
                hintText: '-',
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 8,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: border, width: 1.5),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: border, width: 1.5),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(
                    color: theme.colorScheme.primary,
                    width: 2.0,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LabeledPillRow extends StatelessWidget {
  const _LabeledPillRow({
    super.key,
    required this.label,
    required this.sideTag,
    required this.unit,
    required this.controller,
    required this.isActive,
    required this.isFilled,
    required this.readOnly,
    required this.onFocusChange,
    required this.onChanged,
  });

  final String label;
  final String sideTag;
  final String unit;
  final TextEditingController controller;
  final bool isActive;
  final bool isFilled;
  final bool readOnly;
  final ValueChanged<bool> onFocusChange;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(sideTag, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _DiagramPillInput(
          label: unit,
          unit: unit,
          width: 88,
          controller: controller,
          isActive: isActive,
          isFilled: isFilled,
          readOnly: readOnly,
          onFocusChange: onFocusChange,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
