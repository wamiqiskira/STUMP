import 'dart:async' show unawaited;
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/widgets/clinical_empty_state.dart';
import '../../../core/widgets/clinical_loading_state.dart';
import '../../../database/database.dart';
import '../../annotations/presentation/photo_annotation_painter.dart';
import '../domain/photo_models.dart';
import 'media_providers.dart';

/// Full-screen non-destructive vector annotation studio (Part 14.2).
class PhotoAnnotationScreen extends ConsumerStatefulWidget {
  const PhotoAnnotationScreen({
    super.key,
    required this.caseId,
    required this.photoId,
  });

  final String caseId;
  final String photoId;

  @override
  ConsumerState<PhotoAnnotationScreen> createState() =>
      _PhotoAnnotationScreenState();
}

class _PhotoAnnotationScreenState extends ConsumerState<PhotoAnnotationScreen> {
  static const Uuid _uuid = Uuid();
  static const List<int> _palette = <int>[
    0xFF0F766E, // clinical teal
    0xFFDC2626, // red (pressure/pain)
    0xFF2563EB, // blue (alignment)
    0xFFD97706, // amber (caution)
    0xFF111827, // dark ink
  ];

  bool _loaded = false;
  bool _isSaving = false;
  Photograph? _photo;
  PhotoAnnotationHistory _history = PhotoAnnotationHistory(
    elements: const <AnnotationElement>[],
  );
  AnnotationTool _tool = AnnotationTool.pencil;
  int _colorValue = _palette.first;
  double _strokeWidth = 3.0;
  int _quarterTurns = 0;

  AnnotationElement? _activeElement;
  final List<AnnotationPoint> _pendingAnglePoints = <AnnotationPoint>[];
  String _selectedLabelUnit = 'cm';

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final repo = ref.read(mediaRepositoryProvider);
    final Photograph? photo = await repo.getPhotoById(widget.photoId);
    final PhotoAnnotation? ann = await repo.getLatestAnnotation(widget.photoId);
    if (!mounted) return;
    setState(() {
      _photo = photo;
      _history =
          ann != null
              ? PhotoAnnotationHistory.fromLayersJson(ann.layersJson)
              : PhotoAnnotationHistory(elements: const <AnnotationElement>[]);
      _loaded = true;
    });
  }

  AnnotationPoint _normalize(Offset local, Size size) {
    final double nx = (local.dx / size.width).clamp(0.0, 1.0);
    final double ny = (local.dy / size.height).clamp(0.0, 1.0);
    return AnnotationPoint(x: nx, y: ny);
  }

  Future<void> _handleTapUp(TapUpDetails details, Size size) async {
    final AnnotationPoint pt = _normalize(details.localPosition, size);

    if (_tool == AnnotationTool.eraser) {
      for (final AnnotationElement e in _history.elements.reversed) {
        if (e.hitTest(pt)) {
          setState(() => _history = _history.removeById(e.id));
          break;
        }
      }
      return;
    }

    if (_tool == AnnotationTool.text) {
      final String? text = await showDialog<String>(
        context: context,
        builder:
            (BuildContext ctx) => const _TextInputDialog(
              title: 'Add text label',
              label: 'Clinical label',
              hint: 'e.g. Tender fibular head',
            ),
      );
      if (text == null || text.trim().isEmpty || !mounted) return;
      setState(() {
        _history = _history.add(
          AnnotationElement(
            id: _uuid.v4(),
            tool: AnnotationTool.text,
            colorValue: _colorValue,
            strokeWidth: _strokeWidth,
            points: <AnnotationPoint>[pt],
            label: text.trim(),
          ),
        );
      });
      return;
    }

    if (_tool == AnnotationTool.anatomicalPoint) {
      final String? label = await showDialog<String>(
        context: context,
        builder:
            (BuildContext ctx) => const _TextInputDialog(
              title: 'Mark anatomical point',
              label: 'Landmark name (optional)',
              hint: 'e.g. MPT, Lateral malleolus',
              allowEmpty: true,
            ),
      );
      if (label == null || !mounted) return;
      setState(() {
        _history = _history.add(
          AnnotationElement(
            id: _uuid.v4(),
            tool: AnnotationTool.anatomicalPoint,
            colorValue: _colorValue,
            strokeWidth: _strokeWidth,
            points: <AnnotationPoint>[pt],
            label: label.trim().isEmpty ? null : label.trim(),
          ),
        );
      });
      return;
    }

    if (_tool == AnnotationTool.angleMarker) {
      setState(() {
        _pendingAnglePoints.add(pt);
        if (_pendingAnglePoints.length == 3) {
          _history = _history.add(
            AnnotationElement(
              id: _uuid.v4(),
              tool: AnnotationTool.angleMarker,
              colorValue: _colorValue,
              strokeWidth: _strokeWidth,
              points: List<AnnotationPoint>.from(_pendingAnglePoints),
            ),
          );
          _pendingAnglePoints.clear();
        }
      });
    }
  }

  void _handlePanStart(DragStartDetails details, Size size) {
    if (_tool == AnnotationTool.text ||
        _tool == AnnotationTool.anatomicalPoint ||
        _tool == AnnotationTool.angleMarker) {
      return;
    }
    final AnnotationPoint pt = _normalize(details.localPosition, size);
    if (_tool == AnnotationTool.eraser) {
      for (final AnnotationElement e in _history.elements.reversed) {
        if (e.hitTest(pt)) {
          setState(() => _history = _history.removeById(e.id));
          break;
        }
      }
      return;
    }
    setState(() {
      _activeElement = AnnotationElement(
        id: _uuid.v4(),
        tool: _tool,
        colorValue: _colorValue,
        strokeWidth: _strokeWidth,
        points: <AnnotationPoint>[pt],
      );
    });
  }

  void _handlePanUpdate(DragUpdateDetails details, Size size) {
    final AnnotationPoint pt = _normalize(details.localPosition, size);
    if (_tool == AnnotationTool.eraser) {
      for (final AnnotationElement e in _history.elements.reversed) {
        if (e.hitTest(pt)) {
          setState(() => _history = _history.removeById(e.id));
          break;
        }
      }
      return;
    }
    final AnnotationElement? active = _activeElement;
    if (active == null) return;
    setState(() {
      if (active.tool == AnnotationTool.pencil ||
          active.tool == AnnotationTool.highlight) {
        _activeElement = AnnotationElement(
          id: active.id,
          tool: active.tool,
          colorValue: active.colorValue,
          strokeWidth: active.strokeWidth,
          points: <AnnotationPoint>[...active.points, pt],
        );
      } else {
        _activeElement = AnnotationElement(
          id: active.id,
          tool: active.tool,
          colorValue: active.colorValue,
          strokeWidth: active.strokeWidth,
          points: <AnnotationPoint>[active.points.first, pt],
        );
      }
    });
  }

  Future<void> _handlePanEnd(DragEndDetails details) async {
    final AnnotationElement? active = _activeElement;
    if (active == null) return;
    setState(() => _activeElement = null);

    if (active.tool == AnnotationTool.measurementLine &&
        active.points.length >= 2) {
      final _MeasurementPromptResult? res =
          await showDialog<_MeasurementPromptResult>(
            context: context,
            builder:
                (BuildContext ctx) =>
                    _MeasurementLineDialog(defaultUnit: _selectedLabelUnit),
          );
      if (res == null || !mounted) return;
      _selectedLabelUnit = res.unit;
      setState(() {
        _history = _history.add(
          AnnotationElement(
            id: active.id,
            tool: active.tool,
            colorValue: active.colorValue,
            strokeWidth: active.strokeWidth,
            points: active.points,
            measurementValue: res.value,
            measurementUnit: res.unit,
          ),
        );
      });
      return;
    }

    setState(() {
      _history = _history.add(active);
    });
  }

  Future<void> _saveAnnotations() async {
    if (_isSaving || _photo == null) return;
    setState(() => _isSaving = true);
    try {
      await ref
          .read(mediaRepositoryProvider)
          .saveAnnotation(photographId: _photo!.id, history: _history);
      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Saved ${_history.elements.length} vector annotations (original photo untouched)',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  IconData _toolIcon(AnnotationTool t) => switch (t) {
    AnnotationTool.pencil => Icons.edit_rounded,
    AnnotationTool.eraser => Icons.cleaning_services_outlined,
    AnnotationTool.arrow => Icons.arrow_outward_rounded,
    AnnotationTool.line => Icons.horizontal_rule_rounded,
    AnnotationTool.circle => Icons.circle_outlined,
    AnnotationTool.rectangle => Icons.crop_square_rounded,
    AnnotationTool.text => Icons.text_fields_rounded,
    AnnotationTool.measurementLine => Icons.straighten_rounded,
    AnnotationTool.angleMarker => Icons.architecture_rounded,
    AnnotationTool.anatomicalPoint => Icons.my_location_rounded,
    AnnotationTool.highlight => Icons.brush_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    if (!_loaded) {
      return Scaffold(
        appBar: AppBar(title: const Text('Annotate photo')),
        body: const ClinicalLoadingState(label: 'Loading photograph...'),
      );
    }
    if (_photo == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Annotate photo')),
        body: Center(
          child: ClinicalEmptyState(
            icon: Icons.broken_image_outlined,
            title: 'Photograph not found',
            message: 'Return to the gallery to select a valid photo.',
            actionLabel: 'Back to photos',
            onAction: () => context.go('/cases/${widget.caseId}/photos'),
          ),
        ),
      );
    }

    final File? file =
        _photo!.localPath != null ? File(_photo!.localPath!) : null;
    final bool fileExists = file != null && file.existsSync();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Annotate • ${PhotoCategory.fromValue(_photo!.category).label}',
        ),
        leading: IconButton(
          tooltip: 'Back to gallery',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/cases/${widget.caseId}/photos'),
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Rotate view 90°',
            icon: const Icon(Icons.rotate_right_rounded),
            onPressed:
                () => setState(() => _quarterTurns = (_quarterTurns + 1) % 4),
          ),
          IconButton(
            tooltip: 'Undo',
            icon: const Icon(Icons.undo_rounded),
            onPressed:
                _history.canUndo
                    ? () => setState(() => _history = _history.undo())
                    : null,
          ),
          IconButton(
            tooltip: 'Redo',
            icon: const Icon(Icons.redo_rounded),
            onPressed:
                _history.canRedo
                    ? () => setState(() => _history = _history.redo())
                    : null,
          ),
          IconButton(
            tooltip: 'Clear all',
            icon: const Icon(Icons.clear_all_rounded),
            onPressed:
                _history.elements.isNotEmpty
                    ? () => setState(() => _history = _history.clearAll())
                    : null,
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          // Tool strip covering all 11 Part 14.2 tools
          Material(
            color: theme.colorScheme.surfaceContainerLow,
            child: Column(
              children: <Widget>[
                SizedBox(
                  height: 52,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    children:
                        AnnotationTool.values.map((AnnotationTool t) {
                          final bool selected = _tool == t;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              avatar: Icon(_toolIcon(t), size: 16),
                              label: Text(t.label),
                              selected: selected,
                              onSelected:
                                  (_) => setState(() {
                                    _tool = t;
                                    _pendingAnglePoints.clear();
                                  }),
                            ),
                          );
                        }).toList(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Row(
                    children: <Widget>[
                      ..._palette.map(
                        (int c) => GestureDetector(
                          onTap: () => setState(() => _colorValue = c),
                          child: Container(
                            margin: const EdgeInsets.only(right: 8),
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: Color(c),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color:
                                    _colorValue == c
                                        ? theme.colorScheme.onSurface
                                        : Colors.transparent,
                                width: 2.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Slider(
                          min: 1.5,
                          max: 10.0,
                          value: _strokeWidth,
                          onChanged:
                              (double v) => setState(() => _strokeWidth = v),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_tool == AnnotationTool.angleMarker)
            Container(
              width: double.infinity,
              color: theme.colorScheme.primaryContainer,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Text(
                'Tap 3 points to measure angle (${_pendingAnglePoints.length}/3): '
                'first arm → vertex → second arm.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        border: Border.all(color: theme.dividerColor),
                      ),
                      child: LayoutBuilder(
                        builder: (
                          BuildContext context,
                          BoxConstraints constraints,
                        ) {
                          final Size canvasSize = Size(
                            constraints.maxWidth,
                            constraints.maxHeight,
                          );
                          return GestureDetector(
                            onTapUp:
                                (TapUpDetails d) =>
                                    unawaited(_handleTapUp(d, canvasSize)),
                            onPanStart:
                                (DragStartDetails d) =>
                                    _handlePanStart(d, canvasSize),
                            onPanUpdate:
                                (DragUpdateDetails d) =>
                                    _handlePanUpdate(d, canvasSize),
                            onPanEnd:
                                (DragEndDetails d) =>
                                    unawaited(_handlePanEnd(d)),
                            child: Stack(
                              fit: StackFit.expand,
                              children: <Widget>[
                                RotatedBox(
                                  quarterTurns: _quarterTurns,
                                  child:
                                      fileExists
                                          ? Image.file(
                                            file,
                                            fit: BoxFit.contain,
                                          )
                                          : const Center(
                                            child: Icon(
                                              Icons.image_outlined,
                                              size: 72,
                                            ),
                                          ),
                                ),
                                RepaintBoundary(
                                  child: CustomPaint(
                                    key: const ValueKey<String>(
                                      'annotation_canvas',
                                    ),
                                    painter: PhotoAnnotationPainter(
                                      elements: _history.elements,
                                      activeElement: _activeElement,
                                      pendingAnglePoints: _pendingAnglePoints,
                                      pendingColorValue: _colorValue,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(top: BorderSide(color: theme.dividerColor)),
          ),
          child: Row(
            children: <Widget>[
              Text(
                '${_history.elements.length} vector element(s)',
                style: theme.textTheme.bodyMedium,
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed:
                    _isSaving ? null : () => unawaited(_saveAnnotations()),
                icon: const Icon(Icons.save_outlined, size: 18),
                label: Text(_isSaving ? 'Saving...' : 'Save annotations'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TextInputDialog extends StatefulWidget {
  const _TextInputDialog({
    required this.title,
    required this.label,
    required this.hint,
    this.allowEmpty = false,
  });

  final String title;
  final String label;
  final String hint;
  final bool allowEmpty;

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        decoration: InputDecoration(
          labelText: widget.label,
          hintText: widget.hint,
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!widget.allowEmpty && _ctrl.text.trim().isEmpty) return;
            Navigator.of(context).pop(_ctrl.text);
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}

class _MeasurementPromptResult {
  const _MeasurementPromptResult({required this.value, required this.unit});

  final String value;
  final String unit;
}

class _MeasurementLineDialog extends StatefulWidget {
  const _MeasurementLineDialog({required this.defaultUnit});

  final String defaultUnit;

  @override
  State<_MeasurementLineDialog> createState() => _MeasurementLineDialogState();
}

class _MeasurementLineDialogState extends State<_MeasurementLineDialog> {
  final TextEditingController _valueCtrl = TextEditingController();
  late String _unit;

  @override
  void initState() {
    super.initState();
    _unit = widget.defaultUnit;
  }

  @override
  void dispose() {
    _valueCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Measurement callout'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TextField(
            controller: _valueCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Value (optional reference)',
              hintText: 'e.g. 14.5',
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _unit,
            decoration: const InputDecoration(labelText: 'Unit'),
            items:
                const <String>['cm', 'mm', 'in', 'deg']
                    .map(
                      (String u) =>
                          DropdownMenuItem<String>(value: u, child: Text(u)),
                    )
                    .toList(),
            onChanged: (String? v) {
              if (v != null) setState(() => _unit = v);
            },
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed:
              () => Navigator.of(context).pop(
                _MeasurementPromptResult(
                  value: _valueCtrl.text.trim(),
                  unit: _unit,
                ),
              ),
          child: const Text('Place'),
        ),
      ],
    );
  }
}
