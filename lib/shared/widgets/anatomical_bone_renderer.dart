import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Shared procedural medical-illustration renderer for sculpted osteological
/// bones, articular cartilage, and natural soft-tissue envelopes.
///
/// 100% pure Dart/Canvas (CC0, zero external image assets), fast at 60/120 Hz,
/// and tuned for both warm-cream light mode and pine-slate dark mode.
class NaturalBoneRenderer {
  NaturalBoneRenderer._();

  /// Renders a natural osteological bone with soft ambient occlusion,
  /// multi-stop cylindrical ivory gradient, periosteal specular ridge, and
  /// crisp cortical hairline outline.
  static void drawNaturalBone(
    Canvas canvas,
    Path path, {
    required Rect bounds,
    required bool isDark,
    bool vertical = true,
    Path? highlightRidge,
    double opacity = 1.0,
    double strokeWidth = 1.15,
  }) {
    final double a = opacity.clamp(0.0, 1.0);
    if (a <= 0.01 || bounds.isEmpty) return;

    // 1. Soft ambient occlusion drop shadow for anatomical depth.
    canvas.save();
    canvas.translate(vertical ? 1.5 : 0.8, vertical ? 1.8 : 2.2);
    canvas.drawPath(
      path,
      Paint()
        ..color = (isDark ? Colors.black : const Color(0xFF3E352A)).withValues(
          alpha: (isDark ? 0.34 : 0.14) * a,
        )
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
    );
    canvas.restore();

    // 2. Multi-stop cylindrical osteological ivory gradient.
    final Alignment begin =
        vertical ? const Alignment(-0.85, -0.35) : const Alignment(-0.2, -0.95);
    final Alignment end =
        vertical ? const Alignment(0.9, 0.35) : const Alignment(0.2, 0.95);
    final List<Color> stops =
        isDark
            ? <Color>[
              const Color(0xFFF3ECE0).withValues(alpha: a),
              const Color(0xFFE3D8C3).withValues(alpha: a),
              const Color(0xFFC5B59B).withValues(alpha: a),
              const Color(0xFF93836B).withValues(alpha: a),
            ]
            : <Color>[
              const Color(0xFFFCF9F2).withValues(alpha: a),
              const Color(0xFFF0E8D7).withValues(alpha: a),
              const Color(0xFFD8C9B0).withValues(alpha: a),
              const Color(0xFFB5A286).withValues(alpha: a),
            ];

    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: begin,
          end: end,
          colors: stops,
          stops: const <double>[0.0, 0.36, 0.72, 1.0],
        ).createShader(bounds),
    );

    // 3. Subtle periosteal specular sheen / anatomical crest highlight.
    if (highlightRidge != null) {
      canvas.save();
      canvas.clipPath(path);
      canvas.drawPath(
        highlightRidge,
        Paint()
          ..color = Colors.white.withValues(alpha: (isDark ? 0.38 : 0.56) * a)
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke,
      );
      canvas.restore();
    }

    // 4. Crisp cortical hairline contour.
    canvas.drawPath(
      path,
      Paint()
        ..color = (isDark ? const Color(0xFF7D6F5B) : const Color(0xFF786955))
            .withValues(alpha: 0.88 * a)
        ..strokeWidth = strokeWidth
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
  }

  /// Subtle hyaline articular cartilage tint at joint interfaces.
  static void drawArticularCartilage(
    Canvas canvas,
    Offset center,
    double rx,
    double ry, {
    required bool isDark,
    double rotation = 0,
    double opacity = 1.0,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    if (rotation != 0) canvas.rotate(rotation);
    final Rect r = Rect.fromCenter(
      center: Offset.zero,
      width: rx * 2,
      height: ry * 2,
    );
    canvas.drawOval(
      r,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            (isDark ? const Color(0xFFD5E6E1) : const Color(0xFFE3EFF0))
                .withValues(alpha: 0.72 * opacity),
            (isDark ? const Color(0xFF93B3AC) : const Color(0xFFBBD0D3))
                .withValues(alpha: 0.25 * opacity),
          ],
        ).createShader(r),
    );
    canvas.restore();
  }

  /// Soft directional translucent skin/muscle tissue volume envelope.
  static void drawSculptedTissue(
    Canvas canvas,
    Path path, {
    required Rect bounds,
    required bool isDark,
    bool vertical = false,
    bool isGhost = false,
  }) {
    if (bounds.isEmpty) return;
    final Alignment begin =
        vertical ? const Alignment(-0.9, -0.1) : const Alignment(0.0, -1.0);
    final Alignment end =
        vertical ? const Alignment(0.95, 0.15) : const Alignment(0.0, 1.0);
    final List<Color> colors =
        isGhost
            ? (isDark
                ? <Color>[
                  const Color(0xFF4C685E).withValues(alpha: 0.30),
                  const Color(0xFF2B4239).withValues(alpha: 0.20),
                  const Color(0xFF1A2D26).withValues(alpha: 0.32),
                ]
                : <Color>[
                  const Color(0xFFEAF0EC).withValues(alpha: 0.62),
                  const Color(0xFFDCE5DF).withValues(alpha: 0.45),
                  const Color(0xFFC8D5CE).withValues(alpha: 0.56),
                ])
            : (isDark
                ? <Color>[
                  const Color(0xFF45665B).withValues(alpha: 0.48),
                  const Color(0xFF29443B).withValues(alpha: 0.36),
                  const Color(0xFF1A2E27).withValues(alpha: 0.52),
                ]
                : <Color>[
                  const Color(0xFFF6F1EA).withValues(alpha: 0.90),
                  const Color(0xFFEBE4D9).withValues(alpha: 0.72),
                  const Color(0xFFD8D0C4).withValues(alpha: 0.80),
                ]);

    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: begin,
          end: end,
          colors: colors,
          stops: const <double>[0.0, 0.46, 1.0],
        ).createShader(bounds),
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = (isDark ? const Color(0xFF7FA395) : const Color(0xFF6B7B74))
            .withValues(alpha: isGhost ? 0.32 : 0.46)
        ..strokeWidth = isGhost ? 1.0 : 1.25
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
  }
}

/// Detailed cubic-Bezier osteological path builders for clinical diagrams.
class AnatomicalBonePaths {
  AnatomicalBonePaths._();

  /// Renders a natural anterior pelvis with iliac wings, ASIS, sacrum,
  /// acetabula, pubic arch, ischial tuberosities, and hollow obturator foramina.
  static void drawNaturalPelvis(
    Canvas canvas, {
    required Offset center,
    required double width,
    required double height,
    required bool isDark,
    double opacity = 1.0,
  }) {
    final double hw = width / 2;
    final double hh = height / 2;
    final double cx = center.dx;
    final double cy = center.dy;

    final Path pelvis = Path()..fillType = PathFillType.evenOdd;
    // Outer iliac wing, ASIS, acetabular rim, ischial tuberosity, pubic arch.
    pelvis.moveTo(cx - hw * 0.24, cy - hh * 0.62);
    // Left iliac crest & flare
    pelvis.cubicTo(
      cx - hw * 0.56,
      cy - hh * 0.96,
      cx - hw * 1.02,
      cy - hh * 0.72,
      cx - hw * 0.96,
      cy - hh * 0.14,
    );
    // Left ASIS -> acetabular notch -> ischial tuberosity
    pelvis.cubicTo(
      cx - hw * 0.90,
      cy + hh * 0.14,
      cx - hw * 0.68,
      cy + hh * 0.28,
      cx - hw * 0.62,
      cy + hh * 0.58,
    );
    pelvis.cubicTo(
      cx - hw * 0.56,
      cy + hh * 0.92,
      cx - hw * 0.34,
      cy + hh * 0.98,
      cx - hw * 0.14,
      cy + hh * 0.72,
    );
    // Subpubic arch
    pelvis.quadraticBezierTo(
      cx,
      cy + hh * 0.56,
      cx + hw * 0.14,
      cy + hh * 0.72,
    );
    // Right ischial tuberosity -> acetabulum -> iliac flare
    pelvis.cubicTo(
      cx + hw * 0.34,
      cy + hh * 0.98,
      cx + hw * 0.56,
      cy + hh * 0.92,
      cx + hw * 0.62,
      cy + hh * 0.58,
    );
    pelvis.cubicTo(
      cx + hw * 0.68,
      cy + hh * 0.28,
      cx + hw * 0.90,
      cy + hh * 0.14,
      cx + hw * 0.96,
      cy - hh * 0.14,
    );
    pelvis.cubicTo(
      cx + hw * 1.02,
      cy - hh * 0.72,
      cx + hw * 0.56,
      cy - hh * 0.96,
      cx + hw * 0.24,
      cy - hh * 0.62,
    );
    pelvis.quadraticBezierTo(
      cx,
      cy - hh * 0.80,
      cx - hw * 0.24,
      cy - hh * 0.62,
    );
    pelvis.close();

    // Inner pelvic inlet cutout
    final Path inlet =
        Path()
          ..moveTo(cx, cy - hh * 0.32)
          ..cubicTo(
            cx + hw * 0.36,
            cy - hh * 0.30,
            cx + hw * 0.42,
            cy + hh * 0.08,
            cx + hw * 0.18,
            cy + hh * 0.34,
          )
          ..quadraticBezierTo(
            cx,
            cy + hh * 0.42,
            cx - hw * 0.18,
            cy + hh * 0.34,
          )
          ..cubicTo(
            cx - hw * 0.42,
            cy + hh * 0.08,
            cx - hw * 0.36,
            cy - hh * 0.30,
            cx,
            cy - hh * 0.32,
          )
          ..close();
    pelvis.addPath(inlet, Offset.zero);

    // Bilateral hollow obturator foramina
    pelvis.addOval(
      Rect.fromCenter(
        center: Offset(cx - hw * 0.34, cy + hh * 0.54),
        width: hw * 0.24,
        height: hh * 0.28,
      ),
    );
    pelvis.addOval(
      Rect.fromCenter(
        center: Offset(cx + hw * 0.34, cy + hh * 0.54),
        width: hw * 0.24,
        height: hh * 0.28,
      ),
    );

    final Rect bounds = pelvis.getBounds();
    NaturalBoneRenderer.drawNaturalBone(
      canvas,
      pelvis,
      bounds: bounds,
      isDark: isDark,
      vertical: false,
      opacity: opacity,
      strokeWidth: 1.05,
    );

    // Sacrum subtle contour in the posterior center
    final Path sacrum =
        Path()
          ..moveTo(cx - hw * 0.20, cy - hh * 0.68)
          ..quadraticBezierTo(
            cx,
            cy - hh * 0.80,
            cx + hw * 0.20,
            cy - hh * 0.68,
          )
          ..lineTo(cx + hw * 0.12, cy - hh * 0.20)
          ..quadraticBezierTo(
            cx,
            cy - hh * 0.08,
            cx - hw * 0.12,
            cy - hh * 0.20,
          )
          ..close();
    NaturalBoneRenderer.drawNaturalBone(
      canvas,
      sacrum,
      bounds: sacrum.getBounds(),
      isDark: isDark,
      vertical: false,
      opacity: opacity * 0.92,
      strokeWidth: 0.9,
    );

    // Pubic symphysis line
    canvas.drawLine(
      Offset(cx, cy + hh * 0.42),
      Offset(cx, cy + hh * 0.62),
      Paint()
        ..color = (isDark ? const Color(0xFF7D6F5B) : const Color(0xFF786955))
            .withValues(alpha: 0.65 * opacity)
        ..strokeWidth = 1.2,
    );
  }

  /// Vertical standing femur with spherical head, angled neck, greater/lesser
  /// trochanters, organic bowed shaft, and bilobed distal condyles.
  static void drawVerticalFemur(
    Canvas canvas, {
    required double hipX,
    required double hipY,
    required double kneeX,
    required double kneeY,
    required double shaftWidth,
    required bool isLateralLeft,
    required bool isDark,
    bool truncated = false,
    double opacity = 1.0,
  }) {
    final double lat = isLateralLeft ? -1.0 : 1.0;
    final double len = kneeY - hipY;
    final double headR = shaftWidth * 0.95;
    final double trochX = hipX + lat * shaftWidth * 1.45;
    final double trochY = hipY + len * 0.05;
    final double midX = (trochX + kneeX) / 2 + lat * shaftWidth * 0.22;
    final double midY = hipY + len * 0.52;
    final double sw = shaftWidth * 0.50;

    final Path p = Path();
    if (truncated) {
      p
        ..moveTo(hipX - lat * headR * 0.72, hipY - headR * 0.55)
        ..cubicTo(
          hipX - lat * headR * 1.05,
          hipY + headR * 0.35,
          hipX - lat * headR * 0.15,
          hipY + headR * 0.95,
          hipX + lat * shaftWidth * 0.70,
          hipY + len * 0.18,
        )
        ..quadraticBezierTo(
          midX - lat * sw * 0.95,
          midY,
          kneeX - lat * sw * 0.90,
          kneeY - shaftWidth * 0.35,
        )
        ..quadraticBezierTo(
          kneeX,
          kneeY + shaftWidth * 0.45,
          kneeX + lat * sw * 0.92,
          kneeY - shaftWidth * 0.35,
        )
        ..quadraticBezierTo(
          midX + lat * sw * 0.95,
          midY,
          trochX + lat * sw * 0.85,
          trochY + shaftWidth * 0.30,
        )
        ..cubicTo(
          trochX + lat * sw * 0.75,
          hipY - headR * 0.45,
          hipX + lat * shaftWidth * 0.75,
          hipY - headR * 0.42,
          hipX + lat * shaftWidth * 0.35,
          hipY - headR * 0.65,
        )
        ..quadraticBezierTo(
          hipX - lat * headR * 0.25,
          hipY - headR * 1.08,
          hipX - lat * headR * 0.72,
          hipY - headR * 0.55,
        )
        ..close();
    } else {
      p
        ..moveTo(hipX - lat * headR * 0.72, hipY - headR * 0.55)
        ..cubicTo(
          hipX - lat * headR * 1.05,
          hipY + headR * 0.35,
          hipX - lat * headR * 0.15,
          hipY + headR * 0.95,
          hipX + lat * shaftWidth * 0.70,
          hipY + len * 0.18,
        )
        // Lesser trochanter -> medial shaft -> medial condyle
        ..quadraticBezierTo(
          midX - lat * sw * 0.92,
          midY,
          kneeX - lat * shaftWidth * 1.28,
          kneeY - shaftWidth * 0.42,
        )
        ..cubicTo(
          kneeX - lat * shaftWidth * 1.38,
          kneeY + shaftWidth * 0.28,
          kneeX - lat * shaftWidth * 0.48,
          kneeY + shaftWidth * 0.50,
          kneeX,
          kneeY + shaftWidth * 0.16,
        )
        // Intercondylar notch -> lateral condyle
        ..cubicTo(
          kneeX + lat * shaftWidth * 0.48,
          kneeY + shaftWidth * 0.50,
          kneeX + lat * shaftWidth * 1.36,
          kneeY + shaftWidth * 0.28,
          kneeX + lat * shaftWidth * 1.22,
          kneeY - shaftWidth * 0.42,
        )
        // Lateral shaft -> greater trochanter
        ..quadraticBezierTo(
          midX + lat * sw * 0.95,
          midY,
          trochX + lat * sw * 0.85,
          trochY + shaftWidth * 0.30,
        )
        ..cubicTo(
          trochX + lat * sw * 0.75,
          hipY - headR * 0.48,
          hipX + lat * shaftWidth * 0.72,
          hipY - headR * 0.40,
          hipX + lat * shaftWidth * 0.34,
          hipY - headR * 0.65,
        )
        ..quadraticBezierTo(
          hipX - lat * headR * 0.25,
          hipY - headR * 1.08,
          hipX - lat * headR * 0.72,
          hipY - headR * 0.55,
        )
        ..close();
    }

    final Path ridge =
        Path()
          ..moveTo(trochX, trochY + shaftWidth * 0.7)
          ..quadraticBezierTo(
            midX + lat * sw * 0.15,
            midY,
            kneeX + lat * sw * 0.18,
            kneeY - shaftWidth * 0.65,
          );

    NaturalBoneRenderer.drawArticularCartilage(
      canvas,
      Offset(hipX, hipY - headR * 0.1),
      headR * 0.92,
      headR * 0.92,
      isDark: isDark,
      opacity: opacity * 0.65,
    );
    NaturalBoneRenderer.drawNaturalBone(
      canvas,
      p,
      bounds: p.getBounds(),
      isDark: isDark,
      vertical: true,
      highlightRidge: ridge,
      opacity: opacity,
      strokeWidth: 1.05,
    );
    if (!truncated) {
      NaturalBoneRenderer.drawArticularCartilage(
        canvas,
        Offset(kneeX, kneeY + shaftWidth * 0.34),
        shaftWidth * 1.15,
        shaftWidth * 0.28,
        isDark: isDark,
        opacity: opacity * 0.72,
      );
    }
  }

  /// Rounded inverted-triangular sesamoid patella.
  static void drawPatella(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required bool isDark,
    double opacity = 1.0,
  }) {
    final Path p =
        Path()
          ..moveTo(center.dx - radius * 0.85, center.dy - radius * 0.58)
          ..quadraticBezierTo(
            center.dx,
            center.dy - radius * 0.98,
            center.dx + radius * 0.85,
            center.dy - radius * 0.58,
          )
          ..cubicTo(
            center.dx + radius * 0.98,
            center.dy + radius * 0.18,
            center.dx + radius * 0.38,
            center.dy + radius * 1.05,
            center.dx,
            center.dy + radius * 1.05,
          )
          ..cubicTo(
            center.dx - radius * 0.38,
            center.dy + radius * 1.05,
            center.dx - radius * 0.98,
            center.dy + radius * 0.18,
            center.dx - radius * 0.85,
            center.dy - radius * 0.58,
          )
          ..close();
    NaturalBoneRenderer.drawNaturalBone(
      canvas,
      p,
      bounds: p.getBounds(),
      isDark: isDark,
      opacity: opacity,
      strokeWidth: 0.95,
    );
  }

  /// Vertical standing tibia with bicondylar plateau, anterior tibial crest,
  /// and either medial malleolus or smoothly tapered residual distal tip.
  static void drawVerticalTibia(
    Canvas canvas, {
    required double kneeX,
    required double kneeY,
    required double distalY,
    required double shaftWidth,
    required bool isLateralLeft,
    required bool isDark,
    bool truncated = false,
    double opacity = 1.0,
  }) {
    final double lat = isLateralLeft ? -1.0 : 1.0;
    final double sw = shaftWidth * 0.50;
    final double midY = (kneeY + distalY) * 0.50;
    final double medialShift = -lat * shaftWidth * 0.25;

    final Path p = Path();
    p.moveTo(kneeX - lat * shaftWidth * 1.15, kneeY + shaftWidth * 0.05);
    p.quadraticBezierTo(
      kneeX,
      kneeY - shaftWidth * 0.22,
      kneeX + lat * shaftWidth * 1.12,
      kneeY + shaftWidth * 0.05,
    );
    p.cubicTo(
      kneeX + lat * shaftWidth * 1.05,
      kneeY + shaftWidth * 0.72,
      kneeX + lat * sw * 0.95,
      kneeY + shaftWidth * 1.15,
      kneeX + lat * sw * 0.88,
      midY,
    );
    if (truncated) {
      p.lineTo(kneeX + lat * sw * 0.80, distalY - shaftWidth * 0.45);
      p.quadraticBezierTo(
        kneeX,
        distalY + shaftWidth * 0.25,
        kneeX - lat * sw * 0.82,
        distalY - shaftWidth * 0.45,
      );
    } else {
      // Distal tibial plafond & medial malleolus flare
      p.lineTo(kneeX + lat * sw * 1.05, distalY - shaftWidth * 0.30);
      p.quadraticBezierTo(
        kneeX + lat * sw * 0.55,
        distalY + shaftWidth * 0.16,
        kneeX - lat * sw * 0.95,
        distalY + shaftWidth * 0.34,
      );
      p.quadraticBezierTo(
        kneeX - lat * shaftWidth * 0.88,
        distalY + shaftWidth * 0.12,
        kneeX - lat * sw * 0.95,
        distalY - shaftWidth * 0.45,
      );
    }
    p.quadraticBezierTo(
      kneeX - lat * sw * 0.92 + medialShift * 0.15,
      midY,
      kneeX - lat * shaftWidth * 1.08,
      kneeY + shaftWidth * 0.65,
    );
    p.close();

    final Path crest =
        Path()
          ..moveTo(kneeX, kneeY + shaftWidth * 0.9)
          ..quadraticBezierTo(
            kneeX + medialShift * 0.2,
            midY,
            kneeX,
            distalY - shaftWidth * 0.65,
          );
    NaturalBoneRenderer.drawNaturalBone(
      canvas,
      p,
      bounds: p.getBounds(),
      isDark: isDark,
      highlightRidge: crest,
      opacity: opacity,
      strokeWidth: 1.0,
    );
  }

  /// Slender lateral fibula with diamond head, constricted neck, and distal
  /// lateral malleolus.
  static void drawVerticalFibula(
    Canvas canvas, {
    required double fibX,
    required double headY,
    required double distalY,
    required double shaftWidth,
    required bool isLateralLeft,
    required bool isDark,
    bool truncated = false,
    double opacity = 1.0,
  }) {
    final double lat = isLateralLeft ? -1.0 : 1.0;
    final double fw = shaftWidth * 0.34;
    final double midY = (headY + distalY) * 0.5;
    final Path p =
        Path()
          ..moveTo(fibX, headY - shaftWidth * 0.45)
          ..quadraticBezierTo(
            fibX + lat * fw * 2.1,
            headY,
            fibX + lat * fw * 0.9,
            headY + shaftWidth * 0.62,
          )
          ..quadraticBezierTo(
            fibX + lat * fw * 0.95,
            midY,
            fibX + lat * (truncated ? fw * 0.72 : fw * 1.65),
            distalY - (truncated ? shaftWidth * 0.2 : shaftWidth * 0.08),
          )
          ..quadraticBezierTo(
            fibX,
            distalY + (truncated ? shaftWidth * 0.22 : shaftWidth * 0.65),
            fibX - lat * fw * 0.92,
            distalY - shaftWidth * 0.25,
          )
          ..quadraticBezierTo(
            fibX - lat * fw * 0.85,
            midY,
            fibX - lat * fw * 0.95,
            headY + shaftWidth * 0.62,
          )
          ..quadraticBezierTo(
            fibX - lat * fw * 1.85,
            headY,
            fibX,
            headY - shaftWidth * 0.45,
          )
          ..close();
    NaturalBoneRenderer.drawNaturalBone(
      canvas,
      p,
      bounds: p.getBounds(),
      isDark: isDark,
      opacity: opacity,
      strokeWidth: 0.9,
    );
  }

  /// Natural horizontal distal femur condyles (for side-lying BK diagrams).
  static void drawHorizontalDistalFemur(
    Canvas canvas, {
    required double proximalX,
    required double jointX,
    required double midY,
    required double maxHalfH,
    required bool isDark,
  }) {
    final Path p =
        Path()
          ..moveTo(proximalX, midY - maxHalfH * 0.34)
          ..cubicTo(
            proximalX - (proximalX - jointX) * 0.42,
            midY - maxHalfH * 0.40,
            jointX + (proximalX - jointX) * 0.24,
            midY - maxHalfH * 0.66,
            jointX,
            midY - maxHalfH * 0.42,
          )
          ..cubicTo(
            jointX - (proximalX - jointX) * 0.14,
            midY - maxHalfH * 0.12,
            jointX - (proximalX - jointX) * 0.12,
            midY + maxHalfH * 0.20,
            jointX + (proximalX - jointX) * 0.06,
            midY + maxHalfH * 0.44,
          )
          ..cubicTo(
            jointX + (proximalX - jointX) * 0.28,
            midY + maxHalfH * 0.62,
            proximalX - (proximalX - jointX) * 0.42,
            midY + maxHalfH * 0.38,
            proximalX,
            midY + maxHalfH * 0.34,
          )
          ..close();
    NaturalBoneRenderer.drawArticularCartilage(
      canvas,
      Offset(jointX, midY),
      (proximalX - jointX) * 0.10,
      maxHalfH * 0.44,
      isDark: isDark,
    );
    NaturalBoneRenderer.drawNaturalBone(
      canvas,
      p,
      bounds: p.getBounds(),
      isDark: isDark,
      vertical: false,
    );
  }

  /// Natural horizontal proximal femur (head, neck, trochanter, tapered shaft)
  /// for AK circumferential diagrams.
  static void drawHorizontalProximalFemur(
    Canvas canvas, {
    required double headX,
    required double distalX,
    required double midY,
    required double maxHalfH,
    required bool isDark,
  }) {
    final double span = headX - distalX;
    final Path p =
        Path()
          ..moveTo(headX, midY - maxHalfH * 0.24)
          ..cubicTo(
            headX - span * 0.08,
            midY - maxHalfH * 0.32,
            headX - span * 0.16,
            midY - maxHalfH * 0.56,
            headX - span * 0.26,
            midY - maxHalfH * 0.40,
          )
          ..cubicTo(
            headX - span * 0.38,
            midY - maxHalfH * 0.22,
            distalX + span * 0.18,
            midY - maxHalfH * 0.20,
            distalX,
            midY - maxHalfH * 0.13,
          )
          ..quadraticBezierTo(
            distalX - span * 0.05,
            midY,
            distalX,
            midY + maxHalfH * 0.14,
          )
          ..cubicTo(
            distalX + span * 0.22,
            midY + maxHalfH * 0.22,
            headX - span * 0.32,
            midY + maxHalfH * 0.22,
            headX - span * 0.14,
            midY + maxHalfH * 0.38,
          )
          ..cubicTo(
            headX - span * 0.02,
            midY + maxHalfH * 0.34,
            headX + span * 0.04,
            midY + maxHalfH * 0.06,
            headX,
            midY - maxHalfH * 0.24,
          )
          ..close();

    final Path ridge =
        Path()
          ..moveTo(headX - span * 0.28, midY - maxHalfH * 0.16)
          ..quadraticBezierTo(
            distalX + span * 0.32,
            midY - maxHalfH * 0.04,
            distalX + span * 0.04,
            midY - maxHalfH * 0.03,
          );
    NaturalBoneRenderer.drawNaturalBone(
      canvas,
      p,
      bounds: p.getBounds(),
      isDark: isDark,
      vertical: false,
      highlightRidge: ridge,
    );
  }

  /// Natural horizontal tibia with flared plateau, tibial tuberosity, and
  /// anterior crest highlight.
  static void drawHorizontalTibia(
    Canvas canvas, {
    required double proximalX,
    required double distalX,
    required double midY,
    required double maxHalfH,
    required bool isDark,
    bool truncated = true,
  }) {
    final double span = proximalX - distalX;
    final Path p =
        Path()
          ..moveTo(proximalX, midY - maxHalfH * 0.22)
          ..cubicTo(
            proximalX - span * 0.06,
            midY - maxHalfH * 0.42,
            proximalX - span * 0.20,
            midY - maxHalfH * 0.34,
            proximalX - span * 0.30,
            midY - maxHalfH * 0.20,
          )
          ..quadraticBezierTo(
            distalX + span * 0.32,
            midY - maxHalfH * 0.16,
            distalX,
            midY - (truncated ? maxHalfH * 0.14 : maxHalfH * 0.22),
          )
          ..quadraticBezierTo(
            distalX - span * 0.05,
            midY,
            distalX,
            midY + (truncated ? maxHalfH * 0.15 : maxHalfH * 0.24),
          )
          ..quadraticBezierTo(
            distalX + span * 0.34,
            midY + maxHalfH * 0.18,
            proximalX - span * 0.28,
            midY + maxHalfH * 0.26,
          )
          ..cubicTo(
            proximalX - span * 0.16,
            midY + maxHalfH * 0.44,
            proximalX - span * 0.04,
            midY + maxHalfH * 0.36,
            proximalX,
            midY + maxHalfH * 0.22,
          )
          ..close();

    final Path ridge =
        Path()
          ..moveTo(proximalX - span * 0.10, midY - maxHalfH * 0.09)
          ..quadraticBezierTo(
            distalX + span * 0.40,
            midY - maxHalfH * 0.06,
            distalX + span * 0.05,
            midY - maxHalfH * 0.04,
          );
    NaturalBoneRenderer.drawNaturalBone(
      canvas,
      p,
      bounds: p.getBounds(),
      isDark: isDark,
      vertical: false,
      highlightRidge: ridge,
    );
  }

  /// Natural horizontal fibula with bulbous head, narrow neck, and slender shaft.
  static void drawHorizontalFibula(
    Canvas canvas, {
    required double proximalX,
    required double distalX,
    required double y,
    required double maxHalfH,
    required bool isDark,
  }) {
    final double span = proximalX - distalX;
    final Path p =
        Path()
          ..moveTo(proximalX, y - maxHalfH * 0.06)
          ..cubicTo(
            proximalX - span * 0.06,
            y - maxHalfH * 0.20,
            proximalX - span * 0.18,
            y - maxHalfH * 0.18,
            proximalX - span * 0.24,
            y - maxHalfH * 0.06,
          )
          ..lineTo(distalX, y - maxHalfH * 0.04)
          ..quadraticBezierTo(
            distalX - span * 0.04,
            y + maxHalfH * 0.01,
            distalX,
            y + maxHalfH * 0.06,
          )
          ..lineTo(proximalX - span * 0.24, y + maxHalfH * 0.07)
          ..cubicTo(
            proximalX - span * 0.16,
            y + maxHalfH * 0.14,
            proximalX - span * 0.05,
            y + maxHalfH * 0.13,
            proximalX,
            y + maxHalfH * 0.06,
          )
          ..close();
    NaturalBoneRenderer.drawNaturalBone(
      canvas,
      p,
      bounds: p.getBounds(),
      isDark: isDark,
      vertical: false,
      strokeWidth: 0.95,
    );
  }

  /// Natural lateral/profile foot skeleton (talus, calcaneus, midfoot, rays).
  static void drawNaturalFootProfile(
    Canvas canvas, {
    required Offset ankleCenter,
    required double length,
    required double height,
    required bool isDark,
  }) {
    final double x = ankleCenter.dx;
    final double y = ankleCenter.dy;
    // Calcaneus + midfoot + metatarsal arch
    final Path calc =
        Path()
          ..moveTo(x + length * 0.34, y - height * 0.18)
          ..quadraticBezierTo(
            x + length * 0.44,
            y + height * 0.34,
            x - length * 0.06,
            y + height * 0.56,
          )
          ..quadraticBezierTo(
            x - length * 0.56,
            y + height * 0.42,
            x - length * 0.68,
            y + height * 0.04,
          )
          ..quadraticBezierTo(
            x - length * 0.72,
            y - height * 0.26,
            x - length * 0.20,
            y - height * 0.28,
          )
          ..close();
    NaturalBoneRenderer.drawNaturalBone(
      canvas,
      calc,
      bounds: calc.getBounds(),
      isDark: isDark,
      vertical: false,
      strokeWidth: 1.0,
    );
  }

  /// Natural anterior vertebra with waisted body, transverse & spinous processes.
  static void drawNaturalVertebra(
    Canvas canvas, {
    required Offset center,
    required double width,
    required double height,
    required bool isDark,
    double opacity = 1.0,
  }) {
    final double hw = width / 2;
    final double hh = height / 2;
    final double cx = center.dx;
    final double cy = center.dy;
    final Path v =
        Path()
          ..moveTo(cx - hw * 0.78, cy - hh * 0.85)
          ..quadraticBezierTo(
            cx,
            cy - hh * 0.65,
            cx + hw * 0.78,
            cy - hh * 0.85,
          )
          ..quadraticBezierTo(
            cx + hw * 1.18,
            cy - hh * 0.18,
            cx + hw * 0.78,
            cy + hh * 0.85,
          )
          ..quadraticBezierTo(
            cx,
            cy + hh * 0.68,
            cx - hw * 0.78,
            cy + hh * 0.85,
          )
          ..quadraticBezierTo(
            cx - hw * 1.18,
            cy - hh * 0.18,
            cx - hw * 0.78,
            cy - hh * 0.85,
          )
          ..close();
    NaturalBoneRenderer.drawNaturalBone(
      canvas,
      v,
      bounds: v.getBounds(),
      isDark: isDark,
      vertical: false,
      opacity: opacity,
      strokeWidth: 0.9,
    );
  }

  /// Sculpted organic standing leg silhouette (quads -> knee -> calf -> Achilles -> ankle).
  static Path buildNaturalStandingLegContour({
    required double centerX,
    required double hipY,
    required double kneeY,
    required double distalY,
    required double thighHalfW,
    required bool isLateralLeft,
    bool truncated = false,
  }) {
    final double lat = isLateralLeft ? -1.0 : 1.0;
    final double h = distalY - hipY;
    final double calfY = hipY + (kneeY - hipY) + (distalY - kneeY) * 0.34;
    final double ankleW = thighHalfW * 0.42;
    final double kneeW = thighHalfW * 0.72;
    final double calfW = thighHalfW * 0.80;

    final Path p = Path();
    // Lateral contour descending from greater trochanter
    p.moveTo(centerX + lat * thighHalfW * 1.08, hipY - h * 0.02);
    p.cubicTo(
      centerX + lat * thighHalfW * 1.14,
      hipY + (kneeY - hipY) * 0.36,
      centerX + lat * thighHalfW * 0.88,
      kneeY - (kneeY - hipY) * 0.25,
      centerX + lat * kneeW * 0.96,
      kneeY,
    );
    if (truncated && distalY <= kneeY + (h * 0.06)) {
      // AK rounded residual stump
      p.quadraticBezierTo(
        centerX,
        distalY + thighHalfW * 0.58,
        centerX - lat * thighHalfW * 0.78,
        distalY - thighHalfW * 0.16,
      );
    } else if (truncated) {
      // BK rounded residual calf stump
      p.cubicTo(
        centerX + lat * calfW * 1.02,
        math.min(calfY, distalY - thighHalfW * 0.35),
        centerX + lat * calfW * 0.88,
        distalY - thighHalfW * 0.25,
        centerX + lat * calfW * 0.62,
        distalY - thighHalfW * 0.05,
      );
      p.quadraticBezierTo(
        centerX,
        distalY + thighHalfW * 0.52,
        centerX - lat * calfW * 0.62,
        distalY - thighHalfW * 0.05,
      );
      p.cubicTo(
        centerX - lat * calfW * 0.88,
        distalY - thighHalfW * 0.25,
        centerX - lat * calfW * 1.00,
        math.min(calfY, distalY - thighHalfW * 0.35),
        centerX - lat * kneeW * 0.96,
        kneeY,
      );
    } else {
      // Full lower leg with gastrocnemius belly & tapered ankle
      p.cubicTo(
        centerX + lat * calfW * 1.08,
        calfY,
        centerX + lat * ankleW * 1.32,
        distalY - (distalY - kneeY) * 0.18,
        centerX + lat * ankleW * 0.96,
        distalY - thighHalfW * 0.18,
      );
      // Natural heel/foot contour
      p.quadraticBezierTo(
        centerX + lat * ankleW * 1.55,
        distalY + thighHalfW * 0.28,
        centerX + lat * ankleW * 0.25,
        distalY + thighHalfW * 0.36,
      );
      p.quadraticBezierTo(
        centerX - lat * ankleW * 0.95,
        distalY + thighHalfW * 0.26,
        centerX - lat * ankleW * 0.92,
        distalY - thighHalfW * 0.18,
      );
      p.cubicTo(
        centerX - lat * ankleW * 1.24,
        distalY - (distalY - kneeY) * 0.18,
        centerX - lat * calfW * 1.00,
        calfY,
        centerX - lat * kneeW * 0.94,
        kneeY,
      );
    }
    // Medial thigh ascending toward groin
    p.cubicTo(
      centerX - lat * thighHalfW * 0.84,
      kneeY - (kneeY - hipY) * 0.28,
      centerX - lat * thighHalfW * 1.02,
      hipY + (kneeY - hipY) * 0.32,
      centerX - lat * thighHalfW * 0.72,
      hipY + h * 0.04,
    );
    p.close();
    return p;
  }

  /// Sculpted organic torso silhouette (shoulders -> ribcage -> waist -> iliac crest).
  static Path buildNaturalTorsoContour({
    required double centerX,
    required double topY,
    required double bottomY,
    required double shoulderHalfW,
  }) {
    final double h = bottomY - topY;
    final double waistW = shoulderHalfW * 0.76;
    final double hipW = shoulderHalfW * 0.92;
    return Path()
      ..moveTo(centerX - shoulderHalfW * 0.34, topY)
      ..quadraticBezierTo(
        centerX - shoulderHalfW * 0.94,
        topY + h * 0.06,
        centerX - shoulderHalfW,
        topY + h * 0.20,
      )
      ..cubicTo(
        centerX - shoulderHalfW * 0.96,
        topY + h * 0.44,
        centerX - waistW,
        topY + h * 0.60,
        centerX - hipW,
        topY + h * 0.84,
      )
      ..quadraticBezierTo(
        centerX - hipW * 0.82,
        bottomY + h * 0.04,
        centerX,
        bottomY,
      )
      ..quadraticBezierTo(
        centerX + hipW * 0.82,
        bottomY + h * 0.04,
        centerX + hipW,
        topY + h * 0.84,
      )
      ..cubicTo(
        centerX + waistW,
        topY + h * 0.60,
        centerX + shoulderHalfW * 0.96,
        topY + h * 0.44,
        centerX + shoulderHalfW,
        topY + h * 0.20,
      )
      ..quadraticBezierTo(
        centerX + shoulderHalfW * 0.94,
        topY + h * 0.06,
        centerX + shoulderHalfW * 0.34,
        topY,
      )
      ..close();
  }
}
