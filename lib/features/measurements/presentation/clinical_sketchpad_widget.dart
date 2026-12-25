import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/widgets/clinical_card.dart';
import '../domain/anatomical_diagram_models.dart';

/// Clinic rough-diagram paper sketchpad (pen, length arrow, circ ring, label, eraser).
class ClinicalSketchpadWidget extends StatefulWidget {
  const ClinicalSketchpadWidget({
    super.key,
    required this.initialDoc,
    required this.onSaveSketch,
  });

  final ClinicalSketchDoc initialDoc;
  final ValueChanged<ClinicalSketchDoc> onSaveSketch;

  @override
  State<ClinicalSketchpadWidget> createState() =>
      _ClinicalSketchpadWidgetState();
}

class _ClinicalSketchpadWidgetState extends State<ClinicalSketchpadWidget> {
  static const Uuid _uuid = Uuid();
  SketchSheetTab _activeTab = SketchSheetTab.circumference;
  late Map<SketchSheetTab, SketchBackgroundTemplate> _templates;
  late Map<SketchSheetTab, List<SketchStroke>> _sheetStrokes;
  late Map<SketchSheetTab, List<List<SketchStroke>>> _undoStacks;
  late Map<SketchSheetTab, List<List<SketchStroke>>> _redoStacks;
  SketchTool _tool = SketchTool.pen;
  int _colorValue = 0xFF0F172A;
  String? _armedStamp;
  SketchStroke? _activeStroke;

  SketchBackgroundTemplate get _template => _templates[_activeTab]!;
  List<SketchStroke> get _strokes => _sheetStrokes[_activeTab]!;
  List<List<SketchStroke>> get _undoStack => _undoStacks[_activeTab]!;
  List<List<SketchStroke>> get _redoStack => _redoStacks[_activeTab]!;

  int get _totalMarkCount {
    int sum = 0;
    for (final List<SketchStroke> list in _sheetStrokes.values) {
      sum += list.length;
    }
    return sum;
  }

  static const List<String> _quickStamps = <String>[
    'MPT',
    'Fib head',
    'Distal',
    'Pressure',
    'Relief',
    'Tender',
  ];

  void _loadFromDoc(ClinicalSketchDoc doc) {
    _templates = <SketchSheetTab, SketchBackgroundTemplate>{
      for (final SketchSheetTab tab in SketchSheetTab.values)
        tab: doc.sheetFor(tab).template,
    };
    _sheetStrokes = <SketchSheetTab, List<SketchStroke>>{
      for (final SketchSheetTab tab in SketchSheetTab.values)
        tab: List<SketchStroke>.from(doc.sheetFor(tab).strokes),
    };
    _undoStacks = <SketchSheetTab, List<List<SketchStroke>>>{
      for (final SketchSheetTab tab in SketchSheetTab.values)
        tab: <List<SketchStroke>>[],
    };
    _redoStacks = <SketchSheetTab, List<List<SketchStroke>>>{
      for (final SketchSheetTab tab in SketchSheetTab.values)
        tab: <List<SketchStroke>>[],
    };
  }

  @override
  void initState() {
    super.initState();
    _loadFromDoc(widget.initialDoc);
  }

  @override
  void didUpdateWidget(covariant ClinicalSketchpadWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialDoc.toJsonString() !=
        widget.initialDoc.toJsonString()) {
      _loadFromDoc(widget.initialDoc);
    }
  }

  void _pushHistory() {
    _undoStack.add(List<SketchStroke>.from(_strokes));
    _redoStack.clear();
  }

  List<double> _norm(Offset p, Size s) => <double>[
    (p.dx / s.width).clamp(0.0, 1.0),
    (p.dy / s.height).clamp(0.0, 1.0),
  ];

  void _onPanStart(DragStartDetails d, Size s) {
    final List<double> pt = _norm(d.localPosition, s);
    if (_tool == SketchTool.eraser) {
      _eraseNear(pt);
      return;
    }
    if (_tool == SketchTool.labelPin) return;
    setState(() {
      _activeStroke = SketchStroke(
        id: _uuid.v4(),
        tool: _tool.value,
        colorValue: _colorValue,
        strokeWidth: 2.5,
        points: <List<double>>[pt],
      );
    });
  }

  void _onPanUpdate(DragUpdateDetails d, Size s) {
    final List<double> pt = _norm(d.localPosition, s);
    if (_tool == SketchTool.eraser) {
      _eraseNear(pt);
      return;
    }
    final SketchStroke? cur = _activeStroke;
    if (cur == null) return;
    setState(() {
      if (_tool == SketchTool.pen) {
        _activeStroke = SketchStroke(
          id: cur.id,
          tool: cur.tool,
          colorValue: cur.colorValue,
          strokeWidth: cur.strokeWidth,
          points: <List<double>>[...cur.points, pt],
        );
      } else {
        _activeStroke = SketchStroke(
          id: cur.id,
          tool: cur.tool,
          colorValue: cur.colorValue,
          strokeWidth: cur.strokeWidth,
          points: <List<double>>[cur.points.first, pt],
        );
      }
    });
  }

  void _onPanEnd(DragEndDetails _) {
    final SketchStroke? cur = _activeStroke;
    if (cur == null) return;
    setState(() {
      _pushHistory();
      _strokes.add(cur);
      _activeStroke = null;
    });
  }

  Future<void> _onTapUp(TapUpDetails d, Size s) async {
    final List<double> pt = _norm(d.localPosition, s);
    if (_tool == SketchTool.eraser) {
      _eraseNear(pt);
      return;
    }
    if (_tool != SketchTool.labelPin) return;
    final String? label =
        _armedStamp ??
        await showDialog<String>(
          context: context,
          builder: (BuildContext ctx) => const _SketchLabelDialog(),
        );
    if (label == null || label.trim().isEmpty || !mounted) return;
    setState(() {
      _pushHistory();
      _strokes.add(
        SketchStroke(
          id: _uuid.v4(),
          tool: SketchTool.labelPin.value,
          colorValue: _colorValue,
          strokeWidth: 2.0,
          points: <List<double>>[pt],
          text: label.trim(),
        ),
      );
    });
  }

  void _eraseNear(List<double> target) {
    final int before = _strokes.length;
    final List<SketchStroke> next =
        _strokes.where((SketchStroke st) {
          for (final List<double> p in st.points) {
            final double dx = p[0] - target[0];
            final double dy = p[1] - target[1];
            if (math.sqrt(dx * dx + dy * dy) < 0.055) return false;
          }
          return true;
        }).toList();
    if (next.length != before) {
      setState(() {
        _pushHistory();
        _sheetStrokes[_activeTab] = next;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return ClinicalCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Clinic paper sketchpad (rough diagram)',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Undo',
                icon: const Icon(Icons.undo_rounded, size: 20),
                onPressed:
                    _undoStack.isEmpty
                        ? null
                        : () => setState(() {
                          _redoStack.add(List<SketchStroke>.from(_strokes));
                          _sheetStrokes[_activeTab] = _undoStack.removeLast();
                        }),
              ),
              IconButton(
                tooltip: 'Redo',
                icon: const Icon(Icons.redo_rounded, size: 20),
                onPressed:
                    _redoStack.isEmpty
                        ? null
                        : () => setState(() {
                          _undoStack.add(List<SketchStroke>.from(_strokes));
                          _sheetStrokes[_activeTab] = _redoStack.removeLast();
                        }),
              ),
              IconButton(
                tooltip: 'Clear paper',
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                onPressed:
                    _strokes.isEmpty
                        ? null
                        : () => setState(() {
                          _pushHistory();
                          _strokes.clear();
                        }),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // Separate rough clinic diagram sheets: Circumference, Longitudinal, Sound side, Free / socket
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children:
                  SketchSheetTab.values.map((SketchSheetTab tab) {
                    final int count = _sheetStrokes[tab]!.length;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        key: ValueKey<String>('sketch_tab_${tab.id}'),
                        label: Text(
                          count > 0 ? '${tab.label} ($count)' : tab.label,
                        ),
                        selected: _activeTab == tab,
                        onSelected:
                            (_) => setState(() {
                              _activeTab = tab;
                              _activeStroke = null;
                            }),
                      ),
                    );
                  }).toList(),
            ),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children:
                  SketchBackgroundTemplate.values
                      .map(
                        (SketchBackgroundTemplate t) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            label: Text(t.label),
                            selected: _template == t,
                            onSelected:
                                (_) =>
                                    setState(() => _templates[_activeTab] = t),
                          ),
                        ),
                      )
                      .toList(),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              ...SketchTool.values.map(
                (SketchTool t) => FilterChip(
                  label: Text(t.label),
                  selected: _tool == t && _armedStamp == null,
                  onSelected:
                      (_) => setState(() {
                        _tool = t;
                        if (t != SketchTool.labelPin) {
                          _armedStamp = null;
                        } else {
                          _armedStamp = null;
                        }
                      }),
                ),
              ),
              const SizedBox(width: 6),
              for (final int c in const <int>[
                0xFF0F172A,
                0xFF0F766E,
                0xFFDC2626,
                0xFF2563EB,
              ])
                GestureDetector(
                  onTap: () => setState(() => _colorValue = c),
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: Color(c),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color:
                            _colorValue == c
                                ? theme.colorScheme.primary
                                : Colors.grey.shade400,
                        width: _colorValue == c ? 2.5 : 1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    'Quick stamps:',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ..._quickStamps.map(
                  (String stamp) => Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(stamp),
                      visualDensity: VisualDensity.compact,
                      selected:
                          _tool == SketchTool.labelPin && _armedStamp == stamp,
                      onSelected: (bool selected) {
                        setState(() {
                          if (selected) {
                            _tool = SketchTool.labelPin;
                            _armedStamp = stamp;
                          } else {
                            _armedStamp = null;
                          }
                        });
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            height: 250,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.colorScheme.outline),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints c) {
                  final Size s = Size(c.maxWidth, c.maxHeight);
                  return GestureDetector(
                    onTapUp: (TapUpDetails d) => _onTapUp(d, s),
                    onPanStart: (DragStartDetails d) => _onPanStart(d, s),
                    onPanUpdate: (DragUpdateDetails d) => _onPanUpdate(d, s),
                    onPanEnd: _onPanEnd,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        key: const ValueKey<String>('clinical_sketch_canvas'),
                        size: s,
                        painter: _SketchPainter(
                          template: _template,
                          strokes: _strokes,
                          activeStroke: _activeStroke,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonalIcon(
              onPressed: () {
                final List<ClinicalSketchSheet> builtSheets =
                    SketchSheetTab.values
                        .map(
                          (SketchSheetTab tab) => ClinicalSketchSheet(
                            sheetId: tab.id,
                            label: tab.label,
                            template: _templates[tab]!,
                            strokes: List<SketchStroke>.from(
                              _sheetStrokes[tab]!,
                            ),
                          ),
                        )
                        .toList();
                final ClinicalSketchSheet primary = builtSheets.first;
                widget.onSaveSketch(
                  ClinicalSketchDoc(
                    template: primary.template,
                    strokes: primary.strokes,
                    sheets: builtSheets,
                  ),
                );
              },
              icon: const Icon(Icons.save_outlined, size: 18),
              label: Text('Save sketch ($_totalMarkCount marks)'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SketchPainter extends CustomPainter {
  const _SketchPainter({
    required this.template,
    required this.strokes,
    required this.activeStroke,
  });

  final SketchBackgroundTemplate template;
  final List<SketchStroke> strokes;
  final SketchStroke? activeStroke;

  @override
  void paint(Canvas canvas, Size size) {
    // Faint paper dot grid
    final Paint grid =
        Paint()
          ..color = const Color(0xFFE2E8F0)
          ..strokeWidth = 0.8;
    for (double x = 24; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = 24; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    // Light outline template guide matching the selected clinic sketch background
    final Paint guide =
        Paint()
          ..color = const Color(0xFF94A3B8).withValues(alpha: 0.45)
          ..strokeWidth = 1.6
          ..style = PaintingStyle.stroke;

    switch (template) {
      case SketchBackgroundTemplate.blank:
        break;
      case SketchBackgroundTemplate.bkLimb:
      case SketchBackgroundTemplate.akLimb:
        final Path limb =
            Path()
              ..moveTo(size.width * 0.85, size.height * 0.24)
              ..quadraticBezierTo(
                size.width * 0.45,
                size.height * 0.26,
                size.width * 0.18,
                size.height * 0.34,
              )
              ..quadraticBezierTo(
                size.width * 0.10,
                size.height * 0.50,
                size.width * 0.18,
                size.height * 0.66,
              )
              ..quadraticBezierTo(
                size.width * 0.45,
                size.height * 0.74,
                size.width * 0.85,
                size.height * 0.76,
              );
        canvas.drawPath(limb, guide);
      case SketchBackgroundTemplate.lowerLimbBilateral:
        canvas.drawLine(
          Offset(size.width * 0.42, size.height * 0.14),
          Offset(size.width * 0.42, size.height * 0.88),
          guide,
        );
        canvas.drawLine(
          Offset(size.width * 0.58, size.height * 0.14),
          Offset(size.width * 0.58, size.height * 0.62),
          guide,
        );
        canvas.drawLine(
          Offset(size.width * 0.36, size.height * 0.14),
          Offset(size.width * 0.64, size.height * 0.14),
          guide,
        );
      case SketchBackgroundTemplate.afoFoot:
        final Path foot =
            Path()
              ..moveTo(size.width * 0.35, size.height * 0.18)
              ..lineTo(size.width * 0.35, size.height * 0.78)
              ..lineTo(size.width * 0.72, size.height * 0.78)
              ..quadraticBezierTo(
                size.width * 0.78,
                size.height * 0.72,
                size.width * 0.68,
                size.height * 0.64,
              )
              ..lineTo(size.width * 0.48, size.height * 0.62)
              ..lineTo(size.width * 0.48, size.height * 0.18);
        canvas.drawPath(foot, guide);
      case SketchBackgroundTemplate.upperLimb:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(size.width * 0.50, size.height * 0.50),
              width: size.width * 0.64,
              height: size.height * 0.24,
            ),
            const Radius.circular(36),
          ),
          guide,
        );
      case SketchBackgroundTemplate.spine:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(size.width * 0.50, size.height * 0.50),
              width: size.width * 0.32,
              height: size.height * 0.74,
            ),
            const Radius.circular(28),
          ),
          guide,
        );
        canvas.drawLine(
          Offset(size.width * 0.50, size.height * 0.14),
          Offset(size.width * 0.50, size.height * 0.86),
          guide,
        );
    }

    for (final SketchStroke st in strokes) {
      _paintStroke(canvas, size, st);
    }
    if (activeStroke != null) {
      _paintStroke(canvas, size, activeStroke!);
    }
  }

  void _paintStroke(Canvas canvas, Size size, SketchStroke st) {
    if (st.points.isEmpty) return;
    final Paint paint =
        Paint()
          ..color = Color(st.colorValue)
          ..strokeWidth = st.strokeWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke;

    Offset toPt(List<double> p) =>
        Offset(p[0] * size.width, p[1] * size.height);

    if (st.tool == 'pen') {
      final Path path = Path();
      final Offset p0 = toPt(st.points.first);
      path.moveTo(p0.dx, p0.dy);
      for (int i = 1; i < st.points.length; i++) {
        final Offset pi = toPt(st.points[i]);
        path.lineTo(pi.dx, pi.dy);
      }
      canvas.drawPath(path, paint);
    } else if (st.tool == 'dimension_line' && st.points.length >= 2) {
      final Offset a = toPt(st.points.first);
      final Offset b = toPt(st.points.last);
      canvas.drawLine(a, b, paint);
      final double ang = math.atan2(b.dy - a.dy, b.dx - a.dx) + math.pi / 2;
      canvas.drawLine(
        Offset(a.dx - 7 * math.cos(ang), a.dy - 7 * math.sin(ang)),
        Offset(a.dx + 7 * math.cos(ang), a.dy + 7 * math.sin(ang)),
        paint,
      );
      canvas.drawLine(
        Offset(b.dx - 7 * math.cos(ang), b.dy - 7 * math.sin(ang)),
        Offset(b.dx + 7 * math.cos(ang), b.dy + 7 * math.sin(ang)),
        paint,
      );
    } else if (st.tool == 'circumference_ring' && st.points.length >= 2) {
      final Offset a = toPt(st.points.first);
      final Offset b = toPt(st.points.last);
      canvas.drawOval(Rect.fromPoints(a, b), paint);
    } else if (st.tool == 'label_pin' && st.text != null) {
      final Offset p = toPt(st.points.first);
      canvas.drawCircle(p, 4, Paint()..color = Color(st.colorValue));
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: st.text,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: Color(st.colorValue),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, p.translate(6, -8));
    }
  }

  @override
  bool shouldRepaint(covariant _SketchPainter oldDelegate) {
    return oldDelegate.template != template ||
        oldDelegate.strokes != strokes ||
        oldDelegate.activeStroke != activeStroke;
  }
}

class _SketchLabelDialog extends StatefulWidget {
  const _SketchLabelDialog();

  @override
  State<_SketchLabelDialog> createState() => _SketchLabelDialogState();
}

class _SketchLabelDialogState extends State<_SketchLabelDialog> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add sketch label'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'Measurement or landmark note',
          hintText: 'e.g. 14.5 in, Tender fib head',
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (_ctrl.text.trim().isEmpty) return;
            Navigator.of(context).pop(_ctrl.text.trim());
          },
          child: const Text('Place'),
        ),
      ],
    );
  }
}
