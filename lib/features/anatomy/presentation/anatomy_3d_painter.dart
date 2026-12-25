import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/procedural_anatomy_mesh.dart';
import '../domain/anatomy_models.dart';

/// Render-ready landmark marker projected from standardized 3D model coordinates.
class RenderedLandmark {
  const RenderedLandmark({
    required this.id,
    required this.code,
    required this.label,
    required this.position,
    required this.laterality,
    this.isCustom = false,
    this.isHighlighted = false,
    this.isSelected = false,
  });

  final String id;
  final String code;
  final String label;
  final Vec3 position;
  final String laterality;
  final bool isCustom;
  final bool isHighlighted;
  final bool isSelected;
}

/// Render-ready 3D line/path annotation connecting model-local coordinates.
class RenderedAnatomyPath {
  const RenderedAnatomyPath({
    required this.id,
    required this.points,
    this.label,
    this.colorValue = 0xFF0F766E,
  });

  final String id;
  final List<Vec3> points;
  final String? label;
  final int colorValue;
}

/// True perspective 3D anatomical CustomPainter (zero WebView overhead, 60 FPS offline).
class Anatomy3dPainter extends CustomPainter {
  const Anatomy3dPainter({
    required this.modelId,
    required this.camera,
    required this.landmarks,
    required this.paths,
    required this.showLandmarks,
    required this.sideFilter,
    required this.isDark,
    this.circumferencePlaneY,
  });

  final AnatomyModelId modelId;
  final AnatomyCameraState camera;
  final List<RenderedLandmark> landmarks;
  final List<RenderedAnatomyPath> paths;
  final bool showLandmarks;
  final String sideFilter; // all | right | left
  final bool isDark;
  final double? circumferencePlaneY;

  static Offset project(Vec3 worldPt, AnatomyCameraState camera, Size size) {
    final Vec3 rotated = camera.rotate(worldPt);
    const double fov = 2.8;
    final double depth = fov + rotated.z;
    final double persp = fov / math.max(0.6, depth);
    final double scale = math.min(size.width, size.height) * 0.42 * camera.zoom;
    return Offset(
      (size.width / 2) + (rotated.x * scale * persp) + camera.panX,
      (size.height / 2) - (rotated.y * scale * persp) + camera.panY,
    );
  }

  /// Approximate inverse projection onto the view plane (z = 0 in rotated space).
  static Vec3 unprojectToModelPlane(
    Offset screenPos,
    AnatomyCameraState camera,
    Size size,
  ) {
    final double scale = math.min(size.width, size.height) * 0.42 * camera.zoom;
    final double rx = (screenPos.dx - (size.width / 2) - camera.panX) / scale;
    final double ry = -(screenPos.dy - (size.height / 2) - camera.panY) / scale;
    // Inverse pitch then inverse yaw
    final double cosP = math.cos(-camera.pitch);
    final double sinP = math.sin(-camera.pitch);
    final double y1 = ry * cosP;
    final double z1 = ry * sinP;
    final double cosY = math.cos(-camera.yaw);
    final double sinY = math.sin(-camera.yaw);
    final double wx = (rx * cosY) + (z1 * sinY);
    final double wz = (-rx * sinY) + (z1 * cosY);
    return Vec3(wx.clamp(-1.0, 1.0), y1.clamp(-1.0, 1.0), wz.clamp(-1.0, 1.0));
  }

  double _depthOf(Vec3 p) => camera.rotate(p).z;

  @override
  void paint(Canvas canvas, Size size) {
    _paintReferenceGrid(canvas, size);

    final List<AnatomySegment> segments = ProceduralAnatomyMesh.segmentsFor(
      modelId,
    );

    // Painter's algorithm depth sort (back-to-front)
    final List<AnatomySegment> sorted = List<AnatomySegment>.from(segments)
      ..sort((AnatomySegment a, AnatomySegment b) {
        final double da = (_depthOf(a.start) + _depthOf(a.end)) / 2;
        final double db = (_depthOf(b.start) + _depthOf(b.end)) / 2;
        return da.compareTo(db);
      });

    final double baseScale =
        math.min(size.width, size.height) * 0.42 * camera.zoom;

    for (final AnatomySegment seg in sorted) {
      final bool dimmed =
          sideFilter != 'all' &&
          seg.side != 'midline' &&
          seg.side != sideFilter;
      final Offset p1 = project(seg.start, camera, size);
      final Offset p2 = project(seg.end, camera, size);
      final double midDepth = (_depthOf(seg.start) + _depthOf(seg.end)) / 2;
      final double shade = (0.72 + (midDepth * 0.35)).clamp(0.45, 1.15);

      Color fill = Color(seg.colorValue);
      if (isDark) {
        fill = Color.lerp(const Color(0xFF334155), fill, 0.45)!;
      }
      fill = Color.fromARGB(
        dimmed ? 55 : 235,
        (fill.r * 255 * shade).clamp(0, 255).toInt(),
        (fill.g * 255 * shade).clamp(0, 255).toInt(),
        (fill.b * 255 * shade).clamp(0, 255).toInt(),
      );

      final double r1 = seg.radiusStart * baseScale;
      final double r2 = seg.radiusEnd * baseScale;
      final double avgWidth = (r1 + r2);

      // Draw volumetric shaded limb capsule
      final Paint bodyPaint =
          Paint()
            ..color = fill
            ..strokeWidth = avgWidth
            ..strokeCap = StrokeCap.round
            ..style = PaintingStyle.stroke;
      canvas.drawLine(p1, p2, bodyPaint);

      // Subtle rim / contour outline
      final Paint rimPaint =
          Paint()
            ..color = (isDark ? Colors.white : const Color(0xFF0F172A))
                .withValues(alpha: dimmed ? 0.08 : 0.16)
            ..strokeWidth = 1.0
            ..style = PaintingStyle.stroke;
      canvas.drawLine(p1, p2, rimPaint);

      // Centerline anatomical axis cue
      if (!dimmed) {
        canvas.drawLine(
          p1,
          p2,
          Paint()
            ..color = const Color(0xFF0F766E).withValues(alpha: 0.25)
            ..strokeWidth = 1.2,
        );
      }
    }

    // Circumferential measurement plane visualization (Part 10.4)
    if (circumferencePlaneY != null) {
      _paintCircumferentialPlane(canvas, size, circumferencePlaneY!);
    }

    // Connected lines / measurement paths
    for (final RenderedAnatomyPath pathItem in paths) {
      if (pathItem.points.length < 2) continue;
      final Path p = Path();
      final Offset first = project(pathItem.points.first, camera, size);
      p.moveTo(first.dx, first.dy);
      for (int i = 1; i < pathItem.points.length; i++) {
        final Offset next = project(pathItem.points[i], camera, size);
        p.lineTo(next.dx, next.dy);
      }
      canvas.drawPath(
        p,
        Paint()
          ..color = Color(pathItem.colorValue)
          ..strokeWidth = 2.8
          ..style = PaintingStyle.stroke,
      );
      if (pathItem.label != null && pathItem.label!.isNotEmpty) {
        final Offset mid = project(
          Vec3(
            (pathItem.points.first.x + pathItem.points.last.x) / 2,
            (pathItem.points.first.y + pathItem.points.last.y) / 2,
            (pathItem.points.first.z + pathItem.points.last.z) / 2,
          ),
          camera,
          size,
        );
        _drawBadge(canvas, mid, pathItem.label!, Color(pathItem.colorValue));
      }
    }

    // Anatomical landmarks (depth-sorted)
    if (showLandmarks) {
      final List<RenderedLandmark> sortedLm = List<RenderedLandmark>.from(
        landmarks,
      )..sort((a, b) => _depthOf(a.position).compareTo(_depthOf(b.position)));

      for (final RenderedLandmark lm in sortedLm) {
        final Offset pos = project(lm.position, camera, size);
        final Color dotColor =
            lm.isHighlighted
                ? const Color(0xFFD97706)
                : lm.isSelected
                ? const Color(0xFFDC2626)
                : lm.isCustom
                ? const Color(0xFF2563EB)
                : const Color(0xFF0F766E);
        final double radius = lm.isHighlighted || lm.isSelected ? 8.5 : 6.0;

        canvas.drawCircle(pos, radius, Paint()..color = dotColor);
        canvas.drawCircle(
          pos,
          radius,
          Paint()
            ..color = Colors.white
            ..strokeWidth = 2.0
            ..style = PaintingStyle.stroke,
        );
        if (lm.isHighlighted || lm.isSelected || lm.isCustom) {
          _drawBadge(canvas, pos.translate(0, -18), lm.code, dotColor);
        }
      }
    }
  }

  void _paintReferenceGrid(Canvas canvas, Size size) {
    final Paint gridPaint =
        Paint()
          ..color = (isDark ? Colors.white : Colors.black).withValues(
            alpha: 0.06,
          )
          ..strokeWidth = 1.0;
    const double y = -0.88;
    for (int i = -4; i <= 4; i++) {
      final double v = i * 0.16;
      canvas.drawLine(
        project(Vec3(v, y, -0.64), camera, size),
        project(Vec3(v, y, 0.64), camera, size),
        gridPaint,
      );
      canvas.drawLine(
        project(Vec3(-0.64, y, v), camera, size),
        project(Vec3(0.64, y, v), camera, size),
        gridPaint,
      );
    }
  }

  void _paintCircumferentialPlane(Canvas canvas, Size size, double planeY) {
    const int steps = 40;
    final double cx = modelId == AnatomyModelId.lowerLimb ? 0.14 : 0.0;
    final double rx = modelId == AnatomyModelId.fullBody ? 0.24 : 0.22;
    final double rz = modelId == AnatomyModelId.fullBody ? 0.18 : 0.19;
    final Path ring = Path();
    for (int i = 0; i <= steps; i++) {
      final double t = (i / steps) * math.pi * 2;
      final Offset pt = project(
        Vec3(cx + math.cos(t) * rx, planeY, math.sin(t) * rz),
        camera,
        size,
      );
      if (i == 0) {
        ring.moveTo(pt.dx, pt.dy);
      } else {
        ring.lineTo(pt.dx, pt.dy);
      }
    }
    canvas.drawPath(
      ring,
      Paint()
        ..color = const Color(0xFFD97706).withValues(alpha: 0.16)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      ring,
      Paint()
        ..color = const Color(0xFFD97706)
        ..strokeWidth = 2.6
        ..style = PaintingStyle.stroke,
    );
    final Offset tagPos = project(
      Vec3(cx + rx + 0.04, planeY, 0),
      camera,
      size,
    );
    _drawBadge(
      canvas,
      tagPos,
      'Plane Y=${planeY.toStringAsFixed(2)}',
      const Color(0xFFD97706),
    );
  }

  void _drawBadge(Canvas canvas, Offset center, String text, Color color) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final Rect r = Rect.fromCenter(
      center: center,
      width: tp.width + 10,
      height: tp.height + 4,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(r, const Radius.circular(5)),
      Paint()..color = color.withValues(alpha: 0.94),
    );
    tp.paint(canvas, Offset(r.left + 5, r.top + 2));
  }

  @override
  bool shouldRepaint(covariant Anatomy3dPainter oldDelegate) {
    return oldDelegate.modelId != modelId ||
        oldDelegate.camera != camera ||
        oldDelegate.landmarks != landmarks ||
        oldDelegate.paths != paths ||
        oldDelegate.showLandmarks != showLandmarks ||
        oldDelegate.sideFilter != sideFilter ||
        oldDelegate.circumferencePlaneY != circumferencePlaneY ||
        oldDelegate.isDark != isDark;
  }
}
