import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/procedural_anatomy_mesh.dart';
import '../domain/anatomy_models.dart';

/// Viewing style for the interactive 3D Anatomy Studio viewport.
enum AnatomyDisplayMode {
  tissueAndBones('Tissue + Bones'),
  skeletonFocus('Skeleton'),
  wireframeMesh('Wireframe');

  const AnatomyDisplayMode(this.label);
  final String label;
}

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
    this.colorValue = 0xFF205641,
  });

  final String id;
  final List<Vec3> points;
  final String? label;
  final int colorValue;
}

/// Natural anatomical 3D perspective renderer featuring sculpted soft-tissue
/// volumes, articulated osteological ivory bones, directional lighting,
/// cartilage joint accents, and 1-inch measurement level ruler ticks.
class Anatomy3dPainter extends CustomPainter {
  const Anatomy3dPainter({
    required this.modelId,
    required this.camera,
    required this.landmarks,
    required this.paths,
    required this.showLandmarks,
    required this.sideFilter,
    required this.isDark,
    this.displayMode = AnatomyDisplayMode.tissueAndBones,
    this.circumferencePlaneY,
  });

  final AnatomyModelId modelId;
  final AnatomyCameraState camera;
  final List<RenderedLandmark> landmarks;
  final List<RenderedAnatomyPath> paths;
  final bool showLandmarks;
  final String sideFilter; // all | right | left
  final bool isDark;
  final AnatomyDisplayMode displayMode;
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

  Vec3 _midpoint(Vec3 a, Vec3 b, Vec3 offset) => Vec3(
    (a.x + b.x) / 2 + offset.x,
    (a.y + b.y) / 2 + offset.y,
    (a.z + b.z) / 2 + offset.z,
  );

  @override
  void paint(Canvas canvas, Size size) {
    _paintReferenceGrid(canvas, size);
    _paintOneInchLevelRuler(canvas, size);

    final double baseScale =
        math.min(size.width, size.height) * 0.42 * camera.zoom;

    final List<AnatomySegment> segments = List<AnatomySegment>.from(
      ProceduralAnatomyMesh.segmentsFor(modelId),
    )..sort((AnatomySegment a, AnatomySegment b) {
      final double da = (_depthOf(a.start) + _depthOf(a.end)) / 2;
      final double db = (_depthOf(b.start) + _depthOf(b.end)) / 2;
      return da.compareTo(db);
    });

    final List<AnatomyBone3d> bones = List<AnatomyBone3d>.from(
      ProceduralAnatomyMesh.bonesFor(modelId),
    )..sort((AnatomyBone3d a, AnatomyBone3d b) {
      final double da =
          (_depthOf(a.start) +
              _depthOf(_midpoint(a.start, a.end, a.curveOffset)) +
              _depthOf(a.end)) /
          3;
      final double db =
          (_depthOf(b.start) +
              _depthOf(_midpoint(b.start, b.end, b.curveOffset)) +
              _depthOf(b.end)) /
          3;
      return da.compareTo(db);
    });

    // 1. Back soft-tissue shell (or very faint ghost in Skeleton mode).
    final double tissueAlpha = switch (displayMode) {
      AnatomyDisplayMode.tissueAndBones => 0.42,
      AnatomyDisplayMode.skeletonFocus => 0.14,
      AnatomyDisplayMode.wireframeMesh => 0.24,
    };
    for (final AnatomySegment seg in segments) {
      final bool dimmed =
          sideFilter != 'all' &&
          seg.side != 'midline' &&
          seg.side != sideFilter;
      _paintSculptedTissueSegment(
        canvas,
        size,
        seg,
        baseScale,
        dimmed: dimmed,
        baseAlpha: tissueAlpha,
        showMesh: displayMode == AnatomyDisplayMode.wireframeMesh,
      );
    }

    // 2. Articulated osteological 3D ivory bones (depth-sorted).
    final double boneAlpha = switch (displayMode) {
      AnatomyDisplayMode.tissueAndBones => 0.96,
      AnatomyDisplayMode.skeletonFocus => 1.0,
      AnatomyDisplayMode.wireframeMesh => 0.56,
    };
    for (final AnatomyBone3d bone in bones) {
      final bool dimmed =
          sideFilter != 'all' &&
          bone.side != 'midline' &&
          bone.side != sideFilter;
      _paintBone3d(
        canvas,
        size,
        bone,
        baseScale,
        alpha: dimmed ? boneAlpha * 0.22 : boneAlpha,
      );
    }

    // 3. Delicate foreground Fresnel contour rings in Tissue+Bones mode.
    if (displayMode == AnatomyDisplayMode.tissueAndBones) {
      for (final AnatomySegment seg in segments) {
        final bool dimmed =
            sideFilter != 'all' &&
            seg.side != 'midline' &&
            seg.side != sideFilter;
        if (!dimmed) {
          _paintSubtleSliceRings(canvas, size, seg, alpha: 0.14);
        }
      }
    }

    // Active circumferential plane ring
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

    // Anatomical landmarks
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
                : (isDark ? const Color(0xFF2BD9A8) : const Color(0xFF205641));
        final double radius = lm.isHighlighted || lm.isSelected ? 8.0 : 5.5;

        canvas.drawCircle(pos, radius, Paint()..color = dotColor);
        canvas.drawCircle(
          pos,
          radius,
          Paint()
            ..color = Colors.white
            ..strokeWidth = 1.8
            ..style = PaintingStyle.stroke,
        );
        if (lm.isHighlighted || lm.isSelected || lm.isCustom) {
          _drawBadge(canvas, pos.translate(0, -18), lm.code, dotColor);
        }
      }
    }
  }

  /// Evaluates organic cross-sectional radius along segment parameter `t` in `[0..1]`.
  double _segmentRadiusAt(AnatomySegment seg, double t, {required bool isZ}) {
    final double r0 = isZ ? seg.effRadiusZStart : seg.radiusStart;
    final double r1 = isZ ? seg.effRadiusZEnd : seg.radiusEnd;
    final double base = r0 + (r1 - r0) * t;
    if ((seg.midBulge - 1.0).abs() < 0.005) return base;
    // Smooth Gaussian muscle belly centered at midBulgeT
    final double dist = (t - seg.midBulgeT) / 0.34;
    final double belly = math.exp(-dist * dist);
    return base * (1.0 + (seg.midBulge - 1.0) * belly);
  }

  void _paintSculptedTissueSegment(
    Canvas canvas,
    Size size,
    AnatomySegment seg,
    double baseScale, {
    required bool dimmed,
    required double baseAlpha,
    required bool showMesh,
  }) {
    final double alpha = dimmed ? baseAlpha * 0.25 : baseAlpha;
    const int samples = 14;
    final List<Offset> leftPts = <Offset>[];
    final List<Offset> rightPts = <Offset>[];

    final Offset pStart = project(seg.start, camera, size);
    final Offset pEnd = project(seg.end, camera, size);
    final double dx = pEnd.dx - pStart.dx;
    final double dy = pEnd.dy - pStart.dy;
    final double len = math.sqrt(dx * dx + dy * dy);
    if (len < 1.0) return;
    final double nx = -dy / len;
    final double ny = dx / len;
    final double yawCos = math.cos(camera.yaw).abs();

    for (int i = 0; i <= samples; i++) {
      final double t = i / samples;
      final Vec3 c = Vec3(
        seg.start.x + (seg.end.x - seg.start.x) * t,
        seg.start.y + (seg.end.y - seg.start.y) * t,
        seg.start.z + (seg.end.z - seg.start.z) * t,
      );
      final double rx = _segmentRadiusAt(seg, t, isZ: false);
      final double rz = _segmentRadiusAt(seg, t, isZ: true);
      final double effR =
          (rx * yawCos + rz * (1.0 - yawCos)) * baseScale * 0.56;
      final Offset cp = project(c, camera, size);
      leftPts.add(Offset(cp.dx + nx * effR, cp.dy + ny * effR));
      rightPts.add(Offset(cp.dx - nx * effR, cp.dy - ny * effR));
    }

    final Path hull = Path()..moveTo(leftPts.first.dx, leftPts.first.dy);
    for (int i = 1; i < leftPts.length; i++) {
      hull.lineTo(leftPts[i].dx, leftPts[i].dy);
    }
    for (int i = rightPts.length - 1; i >= 0; i--) {
      hull.lineTo(rightPts[i].dx, rightPts[i].dy);
    }
    hull.close();

    final Rect bounds = hull.getBounds();
    if (!bounds.isEmpty) {
      canvas.drawPath(
        hull,
        Paint()
          ..shader = LinearGradient(
            begin: const Alignment(-0.85, -0.4),
            end: const Alignment(0.9, 0.4),
            colors:
                isDark
                    ? <Color>[
                      const Color(0xFF4F7265).withValues(alpha: alpha * 0.95),
                      const Color(0xFF284138).withValues(alpha: alpha * 0.72),
                      const Color(0xFF152620).withValues(alpha: alpha * 0.92),
                    ]
                    : <Color>[
                      const Color(0xFFF6F1E9).withValues(alpha: alpha * 1.15),
                      const Color(0xFFE5DDD0).withValues(alpha: alpha * 0.85),
                      const Color(0xFFC8BEB0).withValues(alpha: alpha * 0.96),
                    ],
          ).createShader(bounds),
      );
    }

    // Soft Fresnel outer contour rim
    canvas.drawPath(
      hull,
      Paint()
        ..color = (isDark ? const Color(0xFF8DB3A4) : const Color(0xFF6B7B74))
            .withValues(alpha: dimmed ? 0.10 : (showMesh ? 0.46 : 0.30))
        ..strokeWidth = showMesh ? 1.15 : 0.95
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );

    if (showMesh) {
      _paintSubtleSliceRings(canvas, size, seg, alpha: dimmed ? 0.08 : 0.32);
    }
  }

  void _paintSubtleSliceRings(
    Canvas canvas,
    Size size,
    AnatomySegment seg, {
    required double alpha,
  }) {
    final Paint ribPaint =
        Paint()
          ..color = (isDark ? const Color(0xFF9EB5A8) : const Color(0xFF475569))
              .withValues(alpha: alpha)
          ..strokeWidth = 0.85
          ..style = PaintingStyle.stroke;

    const int rings = 5;
    for (int i = 1; i < rings; i++) {
      final double t = i / rings;
      final Vec3 center = Vec3(
        seg.start.x + (seg.end.x - seg.start.x) * t,
        seg.start.y + (seg.end.y - seg.start.y) * t,
        seg.start.z + (seg.end.z - seg.start.z) * t,
      );
      final double rx = _segmentRadiusAt(seg, t, isZ: false) * 0.56;
      final double rz = _segmentRadiusAt(seg, t, isZ: true) * 0.56;
      final Path ring = Path();
      const int steps = 18;
      for (int k = 0; k <= steps; k++) {
        final double a = (k / steps) * math.pi * 2;
        final Offset pt = project(
          Vec3(
            center.x + math.cos(a) * rx,
            center.y,
            center.z + math.sin(a) * rz,
          ),
          camera,
          size,
        );
        if (k == 0) {
          ring.moveTo(pt.dx, pt.dy);
        } else {
          ring.lineTo(pt.dx, pt.dy);
        }
      }
      canvas.drawPath(ring, ribPaint);
    }
  }

  /// Renders a natural osteological 3D bone with curved diaphysis, epiphysis
  /// knobs, bilobed condyles, cartilage glow, and directional ivory shading.
  void _paintBone3d(
    Canvas canvas,
    Size size,
    AnatomyBone3d bone,
    double baseScale, {
    required double alpha,
  }) {
    final Vec3 midCtrl = _midpoint(bone.start, bone.end, bone.curveOffset);
    final Offset p0 = project(bone.start, camera, size);
    final Offset pm = project(midCtrl, camera, size);
    final Offset p1 = project(bone.end, camera, size);

    final Color ivoryHi = (isDark
            ? const Color(0xFFF6F0E4)
            : const Color(0xFFFCF9F2))
        .withValues(alpha: alpha);
    final Color ivoryMid = (isDark
            ? const Color(0xFFDCD0BA)
            : const Color(0xFFE7DCCA))
        .withValues(alpha: alpha);
    final Color ivoryLo = (isDark
            ? const Color(0xFF9C8B72)
            : const Color(0xFFB5A184))
        .withValues(alpha: alpha);
    final Color outlineColor = (isDark
            ? const Color(0xFF6B5D4A)
            : const Color(0xFF7B6B55))
        .withValues(alpha: 0.85 * alpha);

    final double shaftPx = math.max(3.2, bone.shaftRadius * baseScale * 1.15);
    final double proxPx = math.max(
      shaftPx * 1.1,
      bone.effProximalRadius * baseScale * 0.65,
    );
    final double distPx = math.max(
      shaftPx * 1.1,
      bone.effDistalRadius * baseScale * 0.65,
    );

    if (bone.kind == AnatomyBoneKind.cranium) {
      final Rect skullRect = Rect.fromCenter(
        center: Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2),
        width: (p1 - p0).distance * 1.05,
        height: (p1 - p0).distance * 1.24,
      );
      canvas.drawOval(
        skullRect,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.35),
            colors: <Color>[ivoryHi, ivoryMid, ivoryLo],
          ).createShader(skullRect),
      );
      canvas.drawOval(
        skullRect,
        Paint()
          ..color = outlineColor
          ..strokeWidth = 1.2
          ..style = PaintingStyle.stroke,
      );
      return;
    }

    if (bone.kind == AnatomyBoneKind.patella) {
      final double pr = math.max(4.5, bone.shaftRadius * baseScale * 0.56);
      final Rect r = Rect.fromCenter(
        center: pm,
        width: pr * 1.8,
        height: pr * 2.1,
      );
      canvas.drawOval(
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.3, -0.3),
            colors: <Color>[ivoryHi, ivoryMid, ivoryLo],
          ).createShader(r),
      );
      canvas.drawOval(
        r,
        Paint()
          ..color = outlineColor
          ..strokeWidth = 1.0
          ..style = PaintingStyle.stroke,
      );
      return;
    }

    if (bone.kind == AnatomyBoneKind.pelvisWing) {
      final Path wing =
          Path()
            ..moveTo(p0.dx, p0.dy - shaftPx * 0.35)
            ..quadraticBezierTo(
              pm.dx,
              pm.dy - shaftPx * 0.65,
              p1.dx,
              p1.dy - shaftPx * 0.25,
            )
            ..quadraticBezierTo(
              p1.dx,
              p1.dy + shaftPx * 0.65,
              pm.dx,
              pm.dy + shaftPx * 0.58,
            )
            ..quadraticBezierTo(
              p0.dx,
              p0.dy + shaftPx * 0.48,
              p0.dx,
              p0.dy - shaftPx * 0.35,
            )
            ..close();
      final Rect wb = wing.getBounds();
      if (!wb.isEmpty) {
        canvas.drawPath(
          wing,
          Paint()
            ..shader = LinearGradient(
              begin: const Alignment(-0.6, -0.8),
              end: const Alignment(0.6, 0.8),
              colors: <Color>[ivoryHi, ivoryMid, ivoryLo],
            ).createShader(wb),
        );
      }
      canvas.drawPath(
        wing,
        Paint()
          ..color = outlineColor
          ..strokeWidth = 1.15
          ..style = PaintingStyle.stroke,
      );
      return;
    }

    if (bone.kind == AnatomyBoneKind.vertebra) {
      final double span = (p1 - p0).distance;
      final int count = span > shaftPx * 2.5 ? 10 : 1;
      for (int i = 0; i < count; i++) {
        final double t = count == 1 ? 0.5 : i / (count - 1);
        final Offset c = Offset(
          p0.dx + (p1.dx - p0.dx) * t,
          p0.dy + (p1.dy - p0.dy) * t,
        );
        final double vw =
            bone.shaftRadius * baseScale * (count == 1 ? 1.15 : 1.0);
        final double vh =
            count == 1 ? math.max(5.5, span * 0.92) : (span / count) * 0.72;
        final RRect vr = RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: vw, height: vh),
          Radius.circular(vh * 0.28),
        );
        canvas.drawRRect(
          vr,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: <Color>[ivoryHi, ivoryMid, ivoryLo],
            ).createShader(vr.outerRect),
        );
        canvas.drawRRect(
          vr,
          Paint()
            ..color = outlineColor
            ..strokeWidth = 0.9
            ..style = PaintingStyle.stroke,
        );
      }
      return;
    }

    // Curved diaphysis path (used by long bones, ribs, tarsals, carpals).
    final Path curve =
        Path()
          ..moveTo(p0.dx, p0.dy)
          ..quadraticBezierTo(pm.dx, pm.dy, p1.dx, p1.dy);

    // Subtle dark outer periosteal contour stroke
    canvas.drawPath(
      curve,
      Paint()
        ..color = outlineColor
        ..strokeWidth = shaftPx + 2.1
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
    // Warm shaded ivory shaft core
    canvas.drawPath(
      curve,
      Paint()
        ..color = ivoryMid
        ..strokeWidth = shaftPx
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
    // Specular periosteal ridge highlight offset toward upper-left key light
    canvas.save();
    canvas.translate(-shaftPx * 0.16, -shaftPx * 0.14);
    canvas.drawPath(
      curve,
      Paint()
        ..color = ivoryHi.withValues(alpha: 0.72 * alpha)
        ..strokeWidth = math.max(1.2, shaftPx * 0.34)
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
    canvas.restore();

    if (bone.kind == AnatomyBoneKind.rib) return;

    // Sculpted proximal & distal epiphyses / bilobed condyles.
    void drawEpiphysis(Offset c, double r, bool bilobed) {
      if (bilobed) {
        final double off = r * 0.52;
        final Offset a = c.translate(-off, 0);
        final Offset b = c.translate(off, 0);
        for (final Offset lobe in <Offset>[a, b]) {
          final Rect lr = Rect.fromCircle(center: lobe, radius: r * 0.72);
          canvas.drawOval(
            lr,
            Paint()
              ..shader = RadialGradient(
                center: const Alignment(-0.3, -0.35),
                colors: <Color>[ivoryHi, ivoryMid, ivoryLo],
              ).createShader(lr),
          );
          canvas.drawOval(
            lr,
            Paint()
              ..color = outlineColor
              ..strokeWidth = 1.0
              ..style = PaintingStyle.stroke,
          );
        }
        // Subtle hyaline articular cartilage sheen
        canvas.drawOval(
          Rect.fromCenter(center: c, width: r * 1.9, height: r * 0.45),
          Paint()
            ..color = const Color(0xFFD5E6E1).withValues(alpha: 0.45 * alpha),
        );
      } else {
        final Rect er = Rect.fromCircle(center: c, radius: r * 0.78);
        canvas.drawOval(
          er,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-0.35, -0.35),
              colors: <Color>[ivoryHi, ivoryMid, ivoryLo],
            ).createShader(er),
        );
        canvas.drawOval(
          er,
          Paint()
            ..color = outlineColor
            ..strokeWidth = 1.0
            ..style = PaintingStyle.stroke,
        );
      }
    }

    drawEpiphysis(p0, proxPx, bone.bilobedProximal);
    drawEpiphysis(p1, distPx, bone.bilobedDistal);
  }

  /// Vertical 1-inch level ruler ticks along the left margin of the 3D viewport.
  /// Highlights the active circumferential plane inch marker when enabled.
  void _paintOneInchLevelRuler(Canvas canvas, Size size) {
    final Color baseInk = (isDark ? Colors.white : const Color(0xFF172821));
    final Paint tickPaint =
        Paint()
          ..color = baseInk.withValues(alpha: 0.25)
          ..strokeWidth = 1.0;

    final double xBase = 28;
    final double yTop = size.height * 0.14;
    final double yBot = size.height * 0.86;
    canvas.drawLine(Offset(xBase, yTop), Offset(xBase, yBot), tickPaint);

    final int? activeInch =
        circumferencePlaneY == null
            ? null
            : (((1.0 - (circumferencePlaneY! + 1.0) / 2.0) * 12).round()).clamp(
              0,
              12,
            );

    const int inchCount = 12;
    for (int i = 0; i <= inchCount; i++) {
      final double y = yTop + (i / inchCount) * (yBot - yTop);
      final bool isActive = activeInch == i;
      if (isActive) {
        final Paint activePaint =
            Paint()
              ..color = const Color(0xFFD97706)
              ..strokeWidth = 2.0;
        canvas.drawLine(Offset(xBase, y), Offset(xBase + 14, y), activePaint);
        canvas.drawLine(
          Offset(xBase + 18, y),
          Offset(size.width * 0.36, y),
          Paint()
            ..color = const Color(0xFFD97706).withValues(alpha: 0.35)
            ..strokeWidth = 1.0,
        );
      } else {
        canvas.drawLine(Offset(xBase, y), Offset(xBase + 8, y), tickPaint);
      }
      if (i % 2 == 0 || isActive) {
        final TextPainter tp = TextPainter(
          text: TextSpan(
            text: '$i"',
            style: TextStyle(
              fontSize: isActive ? 10.5 : 9.5,
              fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
              color:
                  isActive
                      ? const Color(0xFFD97706)
                      : (isDark ? Colors.white : const Color(0xFF334155))
                          .withValues(alpha: 0.65),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(xBase - tp.width - 3, y - tp.height / 2));
      }
    }
  }

  void _paintReferenceGrid(Canvas canvas, Size size) {
    final Paint gridPaint =
        Paint()
          ..color = (isDark ? Colors.white : Colors.black).withValues(
            alpha: 0.05,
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
      RRect.fromRectAndRadius(r, const Radius.circular(6)),
      Paint()..color = color,
    );
    tp.paint(
      canvas,
      Offset(center.dx - tp.width / 2, center.dy - tp.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant Anatomy3dPainter oldDelegate) {
    return oldDelegate.modelId != modelId ||
        oldDelegate.camera != camera ||
        oldDelegate.landmarks != landmarks ||
        oldDelegate.paths != paths ||
        oldDelegate.showLandmarks != showLandmarks ||
        oldDelegate.sideFilter != sideFilter ||
        oldDelegate.isDark != isDark ||
        oldDelegate.displayMode != displayMode ||
        oldDelegate.circumferencePlaneY != circumferencePlaneY;
  }
}
