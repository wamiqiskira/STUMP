import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../photography/domain/photo_models.dart';

/// Vector CustomPainter rendering all 11 clinical annotation tools (Part 14.2).
class PhotoAnnotationPainter extends CustomPainter {
  const PhotoAnnotationPainter({
    required this.elements,
    this.activeElement,
    this.pendingAnglePoints = const <AnnotationPoint>[],
    this.pendingColorValue = 0xFF0F766E,
  });

  final List<AnnotationElement> elements;
  final AnnotationElement? activeElement;
  final List<AnnotationPoint> pendingAnglePoints;
  final int pendingColorValue;

  @override
  void paint(Canvas canvas, Size size) {
    for (final AnnotationElement element in elements) {
      _paintElement(canvas, size, element);
    }
    if (activeElement != null) {
      _paintElement(canvas, size, activeElement!);
    }
    if (pendingAnglePoints.isNotEmpty) {
      final Paint p =
          Paint()
            ..color = Color(pendingColorValue)
            ..style = PaintingStyle.fill;
      final Paint stroke =
          Paint()
            ..color = Color(pendingColorValue)
            ..strokeWidth = 2.0
            ..style = PaintingStyle.stroke;
      for (int i = 0; i < pendingAnglePoints.length; i++) {
        final Offset o = _toOffset(pendingAnglePoints[i], size);
        canvas.drawCircle(o, 6, p);
        if (i > 0) {
          canvas.drawLine(
            _toOffset(pendingAnglePoints[i - 1], size),
            o,
            stroke,
          );
        }
      }
    }
  }

  Offset _toOffset(AnnotationPoint pt, Size size) {
    return Offset(pt.x * size.width, pt.y * size.height);
  }

  void _paintElement(Canvas canvas, Size size, AnnotationElement e) {
    if (e.points.isEmpty) return;
    final Color baseColor = Color(e.colorValue);
    final Paint strokePaint =
        Paint()
          ..color =
              e.tool == AnnotationTool.highlight
                  ? baseColor.withValues(alpha: 0.35)
                  : baseColor
          ..strokeWidth =
              e.tool == AnnotationTool.highlight
                  ? math.max(e.strokeWidth * 4.5, 16)
                  : e.strokeWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke;

    switch (e.tool) {
      case AnnotationTool.pencil:
      case AnnotationTool.highlight:
        if (e.points.length == 1) {
          canvas.drawCircle(
            _toOffset(e.points.first, size),
            strokePaint.strokeWidth / 2,
            Paint()
              ..color = strokePaint.color
              ..style = PaintingStyle.fill,
          );
        } else {
          final Path path = Path();
          final Offset first = _toOffset(e.points.first, size);
          path.moveTo(first.dx, first.dy);
          for (int i = 1; i < e.points.length; i++) {
            final Offset next = _toOffset(e.points[i], size);
            path.lineTo(next.dx, next.dy);
          }
          canvas.drawPath(path, strokePaint);
        }
      case AnnotationTool.line:
        if (e.points.length >= 2) {
          canvas.drawLine(
            _toOffset(e.points.first, size),
            _toOffset(e.points.last, size),
            strokePaint,
          );
        }
      case AnnotationTool.arrow:
        if (e.points.length >= 2) {
          final Offset start = _toOffset(e.points.first, size);
          final Offset end = _toOffset(e.points.last, size);
          canvas.drawLine(start, end, strokePaint);
          _drawArrowHead(canvas, start, end, baseColor, e.strokeWidth);
        }
      case AnnotationTool.circle:
        if (e.points.length >= 2) {
          final Offset a = _toOffset(e.points.first, size);
          final Offset b = _toOffset(e.points.last, size);
          canvas.drawOval(Rect.fromPoints(a, b), strokePaint);
        }
      case AnnotationTool.rectangle:
        if (e.points.length >= 2) {
          final Offset a = _toOffset(e.points.first, size);
          final Offset b = _toOffset(e.points.last, size);
          canvas.drawRect(Rect.fromPoints(a, b), strokePaint);
        }
      case AnnotationTool.measurementLine:
        if (e.points.length >= 2) {
          final Offset start = _toOffset(e.points.first, size);
          final Offset end = _toOffset(e.points.last, size);
          canvas.drawLine(start, end, strokePaint);
          _drawEndTick(canvas, start, end, strokePaint);
          _drawEndTick(canvas, end, start, strokePaint);
          final String text =
              (e.measurementValue != null &&
                      e.measurementValue!.trim().isNotEmpty)
                  ? '${e.measurementValue!.trim()} ${e.measurementUnit ?? 'cm'}'
                  : (e.label ?? 'Measure');
          final Offset mid = Offset(
            (start.dx + end.dx) / 2,
            (start.dy + end.dy) / 2,
          );
          _drawLabelBadge(canvas, mid, text, baseColor);
        }
      case AnnotationTool.angleMarker:
        if (e.points.length >= 3) {
          final Offset a = _toOffset(e.points[0], size);
          final Offset vertex = _toOffset(e.points[1], size);
          final Offset b = _toOffset(e.points[2], size);
          canvas.drawLine(a, vertex, strokePaint);
          canvas.drawLine(vertex, b, strokePaint);
          canvas.drawCircle(vertex, 4.5, Paint()..color = baseColor);
          final double? deg = e.angleDegrees;
          if (deg != null) {
            final double ang1 = math.atan2(a.dy - vertex.dy, a.dx - vertex.dx);
            final double ang2 = math.atan2(b.dy - vertex.dy, b.dx - vertex.dx);
            double sweep = ang2 - ang1;
            while (sweep > math.pi) {
              sweep -= 2 * math.pi;
            }
            while (sweep < -math.pi) {
              sweep += 2 * math.pi;
            }
            canvas.drawArc(
              Rect.fromCircle(center: vertex, radius: 24),
              ang1,
              sweep,
              false,
              strokePaint..strokeWidth = 1.8,
            );
            _drawLabelBadge(
              canvas,
              vertex.translate(0, -28),
              '${deg.toStringAsFixed(1)}°',
              baseColor,
            );
          }
        }
      case AnnotationTool.anatomicalPoint:
        final Offset pt = _toOffset(e.points.first, size);
        final Paint fill = Paint()..color = baseColor;
        final Paint ring =
            Paint()
              ..color = Colors.white
              ..strokeWidth = 2.0
              ..style = PaintingStyle.stroke;
        canvas.drawCircle(pt, 7, fill);
        canvas.drawCircle(pt, 7, ring);
        canvas.drawLine(
          pt.translate(-12, 0),
          pt.translate(12, 0),
          strokePaint..strokeWidth = 1.5,
        );
        canvas.drawLine(
          pt.translate(0, -12),
          pt.translate(0, 12),
          strokePaint..strokeWidth = 1.5,
        );
        if (e.label != null && e.label!.trim().isNotEmpty) {
          _drawLabelBadge(canvas, pt.translate(0, -22), e.label!, baseColor);
        }
      case AnnotationTool.text:
        final Offset pt = _toOffset(e.points.first, size);
        _drawLabelBadge(
          canvas,
          pt,
          (e.label != null && e.label!.trim().isNotEmpty) ? e.label! : 'Note',
          baseColor,
        );
      case AnnotationTool.eraser:
        break;
    }
  }

  void _drawArrowHead(
    Canvas canvas,
    Offset start,
    Offset end,
    Color color,
    double strokeWidth,
  ) {
    final double angle = math.atan2(end.dy - start.dy, end.dx - start.dx);
    final double headLen = math.max(12.0, strokeWidth * 4.0);
    final Path head =
        Path()
          ..moveTo(end.dx, end.dy)
          ..lineTo(
            end.dx - headLen * math.cos(angle - math.pi / 6),
            end.dy - headLen * math.sin(angle - math.pi / 6),
          )
          ..lineTo(
            end.dx - headLen * math.cos(angle + math.pi / 6),
            end.dy - headLen * math.sin(angle + math.pi / 6),
          )
          ..close();
    canvas.drawPath(head, Paint()..color = color);
  }

  void _drawEndTick(Canvas canvas, Offset at, Offset toward, Paint paint) {
    final double angle =
        math.atan2(toward.dy - at.dy, toward.dx - at.dx) + (math.pi / 2);
    const double half = 8.0;
    canvas.drawLine(
      Offset(at.dx - half * math.cos(angle), at.dy - half * math.sin(angle)),
      Offset(at.dx + half * math.cos(angle), at.dy + half * math.sin(angle)),
      paint,
    );
  }

  void _drawLabelBadge(Canvas canvas, Offset center, String text, Color color) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final Rect bg = Rect.fromCenter(
      center: center,
      width: tp.width + 12,
      height: tp.height + 6,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bg, const Radius.circular(6)),
      Paint()..color = color.withValues(alpha: 0.92),
    );
    tp.paint(canvas, Offset(bg.left + 6, bg.top + 3));
  }

  @override
  bool shouldRepaint(covariant PhotoAnnotationPainter oldDelegate) {
    return oldDelegate.elements != elements ||
        oldDelegate.activeElement != activeElement ||
        oldDelegate.pendingAnglePoints != pendingAnglePoints ||
        oldDelegate.pendingColorValue != pendingColorValue;
  }
}
