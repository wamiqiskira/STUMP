import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../domain/anatomical_diagram_models.dart';

/// Shared clinical illustration palette inspired by the Ottobock reference sheets.
class _DiagramPalette {
  static const Color boneFill = Color(0xFFECE6DC);
  static const Color boneShadow = Color(0xFFD0C7B9);
  static const Color boneOutline = Color(0xFF8C8478);
  static const Color ghostFill = Color(0xFFF1F5F9);
  static const Color ghostOutline = Color(0xFFCBD5E1);
  static const Color meshLine = Color(0xFF475569);
  static const Color activeTeal = Color(0xFF205641);
  static const Color activeMintDark = Color(0xFF2BD9A8);
  static const Color landmarkDot = Color(0xFF172821);
  static const Color bracketLine = Color(0xFF203A31);
}

/// High-detail Ottobock-style horizontal wireframe + skeletal circumferential diagram.
///
/// Renders anatomically accurate internal bone silhouettes inside a translucent
/// curved wireframe mesh across all 5 clinical families (BK, AK, Upper Limb,
/// AFO/KAFO, and Spinal/Trunk), with vertical callout stems dropping straight
/// down to align pixel-for-pixel with the pill input row below.
class OttobockCircumferentialPainter extends CustomPainter {
  const OttobockCircumferentialPainter({
    required this.family,
    required this.stations,
    required this.activeIndex,
    required this.filledIndices,
    required this.isLeftSide,
    required this.isDark,
  });

  final DiagramFamily family;
  final List<CircumferenceStationSpec> stations;
  final int? activeIndex;
  final Set<int> filledIndices;
  final bool isLeftSide;
  final bool isDark;

  /// Returns the screen X fraction `[0..1]` for [st] honoring left/right mirroring.
  static double screenXFraction(
    CircumferenceStationSpec st, {
    required bool isLeftSide,
  }) => isLeftSide ? (1.0 - st.normalizedX) : st.normalizedX;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double limbTop = h * 0.14;
    final double limbBottom = h * 0.72;
    final double limbMidY = (limbTop + limbBottom) / 2;
    final double maxHalfH = (limbBottom - limbTop) * 0.48;

    // Optional horizontal flip for left/right anatomical parity.
    canvas.save();
    if (isLeftSide) {
      canvas.translate(w, 0);
      canvas.scale(-1, 1);
    }

    // 1. Soft translucent body silhouette under the wireframe
    final Path silhouette = _buildSilhouettePath(w, limbMidY, maxHalfH);
    canvas.drawPath(
      silhouette,
      Paint()
        ..color =
            isDark
                ? const Color(0xFF334155).withValues(alpha: 0.45)
                : const Color(0xFFF1F5F9).withValues(alpha: 0.90),
    );

    // 2. Detailed anatomical bones inside the limb/trunk
    _paintInternalAnatomy(canvas, w, limbMidY, maxHalfH);

    // 3. Curved Ottobock-style translucent wireframe mesh
    _paintWireframeMesh(canvas, w, limbMidY, maxHalfH, silhouette);

    canvas.restore();

    // 4. Crisp vertical callout stems dropping straight down to pill inputs.
    // Reused paints outside loop to avoid GC churn on 60/120 Hz repaints.
    final Color accentColor =
        isDark ? _DiagramPalette.activeMintDark : _DiagramPalette.activeTeal;
    final Color stemBase =
        isDark ? const Color(0xFF9EB5A8) : _DiagramPalette.bracketLine;
    final Color idleRing =
        isDark
            ? Colors.white.withValues(alpha: 0.35)
            : _DiagramPalette.meshLine.withValues(alpha: 0.45);
    final Color idleText =
        isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155);

    final Paint ringPaint = Paint()..style = PaintingStyle.stroke;
    final Paint dotPaint = Paint();
    final Paint stemPaint = Paint();

    for (final CircumferenceStationSpec st in stations) {
      final double drawX = screenXFraction(st, isLeftSide: isLeftSide) * w;
      final double profileT = (1.0 - ((st.normalizedX - 0.10) / 0.78)).clamp(
        0.0,
        1.0,
      );
      final double halfH = _contourHalfHeight(profileT, maxHalfH);
      final double bottomEdgeY = limbMidY + halfH;
      final bool isActive = activeIndex == st.index;
      final bool isFilled = filledIndices.contains(st.index);

      final Color lineColor =
          isActive
              ? accentColor
              : isFilled
              ? accentColor.withValues(alpha: 0.78)
              : stemBase;

      ringPaint
        ..color =
            isActive
                ? accentColor
                : isFilled
                ? accentColor.withValues(alpha: 0.55)
                : idleRing
        ..strokeWidth = isActive ? 2.8 : (isFilled ? 1.8 : 1.1);

      final Rect oval = Rect.fromCenter(
        center: Offset(drawX, limbMidY),
        width: math.max(10.0, halfH * 0.24),
        height: halfH * 2,
      );
      canvas.drawArc(oval, -math.pi / 2, math.pi, false, ringPaint);

      dotPaint.color = lineColor;
      canvas.drawCircle(
        Offset(drawX, bottomEdgeY),
        isActive ? 4.2 : 2.9,
        dotPaint,
      );

      stemPaint
        ..color = lineColor
        ..strokeWidth = isActive ? 2.3 : 1.4;
      canvas.drawLine(
        Offset(drawX, bottomEdgeY),
        Offset(drawX, h - 1),
        stemPaint,
      );

      // Tiny horizontal tick mark anchoring cleanly above the pill row
      canvas.drawLine(
        Offset(drawX - 4, h - 1),
        Offset(drawX + 4, h - 1),
        stemPaint,
      );

      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: st.offsetLabel,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
            color: isActive ? accentColor : idleText,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(drawX - tp.width / 2, limbMidY - halfH - 15));
    }
  }

  /// Anatomical half-height taper from proximal (0 = right) to distal rounded tip (1 = left).
  double _contourHalfHeight(double tFromProximal, double maxHalfH) {
    switch (family) {
      case DiagramFamily.bkProsthetic:
        if (tFromProximal > 0.84) {
          final double u = ((tFromProximal - 0.84) / 0.16).clamp(0.0, 1.0);
          return maxHalfH * 0.66 * math.sqrt(math.max(0.06, 1.0 - u * u));
        }
        return maxHalfH *
            (0.98 -
                (0.28 * tFromProximal) +
                0.04 * math.sin(tFromProximal * math.pi));
      case DiagramFamily.akProsthetic:
        if (tFromProximal > 0.86) {
          final double u = ((tFromProximal - 0.86) / 0.14).clamp(0.0, 1.0);
          return maxHalfH * 0.60 * math.sqrt(math.max(0.06, 1.0 - u * u));
        }
        return maxHalfH * (1.02 - (0.42 * tFromProximal));
      case DiagramFamily.upperLimbProsthetic:
        if (tFromProximal > 0.86) {
          final double u = ((tFromProximal - 0.86) / 0.14).clamp(0.0, 1.0);
          return maxHalfH * 0.56 * math.sqrt(math.max(0.06, 1.0 - u * u));
        }
        return maxHalfH *
            (0.86 -
                (0.28 * tFromProximal) +
                0.05 * math.sin(tFromProximal * math.pi * 1.2));
      case DiagramFamily.lowerLimbOrthotic:
        return maxHalfH *
            (0.92 -
                (0.32 * tFromProximal) +
                0.08 * math.sin(tFromProximal * math.pi * 1.4));
      case DiagramFamily.spinalOrthotic:
        return maxHalfH *
            (0.84 + 0.12 * math.sin(tFromProximal * math.pi * 1.9));
    }
  }

  Path _buildSilhouettePath(double w, double midY, double maxHalfH) {
    final Path path = Path();
    const int samples = 36;
    for (int i = 0; i <= samples; i++) {
      final double t = i / samples; // 0=proximal right, 1=distal left
      final double x = w * (0.91 - (t * 0.83));
      final double y = midY - _contourHalfHeight(t, maxHalfH);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    for (int i = samples; i >= 0; i--) {
      final double t = i / samples;
      final double x = w * (0.91 - (t * 0.83));
      final double y = midY + _contourHalfHeight(t, maxHalfH);
      path.lineTo(x, y);
    }
    path.close();
    return path;
  }

  void _paintWireframeMesh(
    Canvas canvas,
    double w,
    double midY,
    double maxHalfH,
    Path silhouette,
  ) {
    final Paint meshPaint =
        Paint()
          ..color = (isDark
                  ? const Color(0xFF94A3B8)
                  : _DiagramPalette.meshLine)
              .withValues(alpha: 0.28)
          ..strokeWidth = 0.85
          ..style = PaintingStyle.stroke;

    const List<double> fracLevels = <double>[
      -0.85,
      -0.58,
      -0.30,
      0.0,
      0.30,
      0.58,
      0.85,
    ];
    for (final double f in fracLevels) {
      final Path rib = Path();
      const int steps = 28;
      for (int i = 0; i <= steps; i++) {
        final double t = i / steps;
        final double x = w * (0.91 - (t * 0.83));
        final double y = midY + (_contourHalfHeight(t, maxHalfH) * f);
        if (i == 0) {
          rib.moveTo(x, y);
        } else {
          rib.lineTo(x, y);
        }
      }
      canvas.drawPath(rib, meshPaint);
    }

    const int ringCount = 15;
    for (int i = 0; i <= ringCount; i++) {
      final double t = i / ringCount;
      final double x = w * (0.91 - (t * 0.83));
      final double hh = _contourHalfHeight(t, maxHalfH);
      final Rect oval = Rect.fromCenter(
        center: Offset(x, midY),
        width: math.max(8.0, hh * 0.22),
        height: hh * 2,
      );
      canvas.drawArc(oval, -math.pi / 2, math.pi, false, meshPaint);
    }

    canvas.drawPath(
      silhouette,
      Paint()
        ..color = (isDark ? const Color(0xFFCBD5E1) : _DiagramPalette.meshLine)
            .withValues(alpha: 0.58)
        ..strokeWidth = 1.25
        ..style = PaintingStyle.stroke,
    );
  }

  void _paintInternalAnatomy(
    Canvas canvas,
    double w,
    double midY,
    double maxHalfH,
  ) {
    final Paint boneFill = Paint()..color = _DiagramPalette.boneFill;
    final Paint boneShade =
        Paint()..color = _DiagramPalette.boneShadow.withValues(alpha: 0.55);
    final Paint boneStroke =
        Paint()
          ..color = _DiagramPalette.boneOutline
          ..strokeWidth = 1.15
          ..style = PaintingStyle.stroke;
    final Paint dotPaint = Paint()..color = _DiagramPalette.landmarkDot;

    void drawBone(Path p) {
      canvas.drawPath(p, boneFill);
      canvas.save();
      canvas.clipPath(p);
      canvas.drawRect(
        Rect.fromLTRB(0, midY + maxHalfH * 0.12, w, midY + maxHalfH),
        boneShade,
      );
      canvas.restore();
      canvas.drawPath(p, boneStroke);
    }

    switch (family) {
      case DiagramFamily.bkProsthetic:
        // Distal femur condyles (proximal right)
        final Path femur =
            Path()
              ..moveTo(w * 0.90, midY - maxHalfH * 0.50)
              ..quadraticBezierTo(
                w * 0.72,
                midY - maxHalfH * 0.62,
                w * 0.67,
                midY - maxHalfH * 0.36,
              )
              ..quadraticBezierTo(
                w * 0.64,
                midY,
                w * 0.68,
                midY + maxHalfH * 0.38,
              )
              ..quadraticBezierTo(
                w * 0.75,
                midY + maxHalfH * 0.56,
                w * 0.90,
                midY + maxHalfH * 0.44,
              )
              ..close();
        drawBone(femur);

        // Tibia (central bone tapering distally)
        final Path tibia =
            Path()
              ..moveTo(w * 0.64, midY - maxHalfH * 0.24)
              ..quadraticBezierTo(
                w * 0.61,
                midY - maxHalfH * 0.38,
                w * 0.50,
                midY - maxHalfH * 0.24,
              )
              ..lineTo(w * 0.16, midY - maxHalfH * 0.16)
              ..quadraticBezierTo(
                w * 0.12,
                midY + maxHalfH * 0.02,
                w * 0.16,
                midY + maxHalfH * 0.18,
              )
              ..lineTo(w * 0.50, midY + maxHalfH * 0.22)
              ..quadraticBezierTo(
                w * 0.62,
                midY + maxHalfH * 0.36,
                w * 0.65,
                midY + maxHalfH * 0.20,
              )
              ..close();
        drawBone(tibia);

        // Fibula (superior slender bone with fibular head)
        final Path fibula =
            Path()
              ..moveTo(w * 0.59, midY - maxHalfH * 0.44)
              ..quadraticBezierTo(
                w * 0.54,
                midY - maxHalfH * 0.54,
                w * 0.49,
                midY - maxHalfH * 0.42,
              )
              ..lineTo(w * 0.20, midY - maxHalfH * 0.34)
              ..quadraticBezierTo(
                w * 0.17,
                midY - maxHalfH * 0.29,
                w * 0.20,
                midY - maxHalfH * 0.25,
              )
              ..lineTo(w * 0.50, midY - maxHalfH * 0.30)
              ..quadraticBezierTo(
                w * 0.58,
                midY - maxHalfH * 0.29,
                w * 0.59,
                midY - maxHalfH * 0.44,
              )
              ..close();
        drawBone(fibula);

        // Patella
        final Rect patella = Rect.fromCenter(
          center: Offset(w * 0.67, midY - maxHalfH * 0.44),
          width: w * 0.055,
          height: maxHalfH * 0.24,
        );
        canvas.drawOval(patella, boneFill);
        canvas.drawOval(patella, boneStroke);

        canvas.drawCircle(
          Offset(w * 0.66, midY + maxHalfH * 0.02),
          3.6,
          dotPaint,
        ); // MPT
        canvas.drawCircle(
          Offset(w * 0.55, midY - maxHalfH * 0.50),
          3.6,
          dotPaint,
        ); // Fibular head
        canvas.drawCircle(
          Offset(w * 0.13, midY + maxHalfH * 0.01),
          3.6,
          dotPaint,
        ); // Distal end

      case DiagramFamily.akProsthetic:
        // Pelvis / ischial acetabulum arc on proximal right
        final Path pelvis =
            Path()
              ..moveTo(w * 0.90, midY - maxHalfH * 0.62)
              ..quadraticBezierTo(
                w * 0.78,
                midY - maxHalfH * 0.58,
                w * 0.78,
                midY - maxHalfH * 0.10,
              )
              ..quadraticBezierTo(
                w * 0.78,
                midY + maxHalfH * 0.46,
                w * 0.90,
                midY + maxHalfH * 0.54,
              )
              ..close();
        drawBone(pelvis);

        // Femoral head + greater trochanter + shaft tapered distally
        final Path femur =
            Path()
              ..moveTo(w * 0.80, midY - maxHalfH * 0.20)
              ..quadraticBezierTo(
                w * 0.72,
                midY - maxHalfH * 0.48,
                w * 0.63,
                midY - maxHalfH * 0.24,
              )
              ..lineTo(w * 0.18, midY - maxHalfH * 0.15)
              ..quadraticBezierTo(
                w * 0.14,
                midY,
                w * 0.18,
                midY + maxHalfH * 0.16,
              )
              ..lineTo(w * 0.66, midY + maxHalfH * 0.24)
              ..quadraticBezierTo(
                w * 0.77,
                midY + maxHalfH * 0.36,
                w * 0.80,
                midY + maxHalfH * 0.08,
              )
              ..close();
        drawBone(femur);

        canvas.drawCircle(
          Offset(w * 0.78, midY + maxHalfH * 0.38),
          3.6,
          dotPaint,
        ); // Ischial tuberosity
        canvas.drawCircle(
          Offset(w * 0.69, midY - maxHalfH * 0.42),
          3.6,
          dotPaint,
        ); // Greater trochanter
        canvas.drawCircle(Offset(w * 0.14, midY), 3.6, dotPaint); // Distal end

      case DiagramFamily.upperLimbProsthetic:
        // Distal humerus & epicondyles (proximal right)
        final Path humerus =
            Path()
              ..moveTo(w * 0.90, midY - maxHalfH * 0.22)
              ..lineTo(w * 0.66, midY - maxHalfH * 0.34)
              ..quadraticBezierTo(
                w * 0.62,
                midY,
                w * 0.66,
                midY + maxHalfH * 0.34,
              )
              ..lineTo(w * 0.90, midY + maxHalfH * 0.22)
              ..close();
        drawBone(humerus);

        // Ulna (lower/posterior forearm bone)
        final Path ulna =
            Path()
              ..moveTo(w * 0.64, midY + maxHalfH * 0.10)
              ..lineTo(w * 0.17, midY + maxHalfH * 0.08)
              ..quadraticBezierTo(
                w * 0.14,
                midY + maxHalfH * 0.15,
                w * 0.17,
                midY + maxHalfH * 0.22,
              )
              ..lineTo(w * 0.64, midY + maxHalfH * 0.28)
              ..close();
        drawBone(ulna);

        // Radius (upper/anterior forearm bone)
        final Path radius =
            Path()
              ..moveTo(w * 0.62, midY - maxHalfH * 0.24)
              ..lineTo(w * 0.18, midY - maxHalfH * 0.18)
              ..quadraticBezierTo(
                w * 0.15,
                midY - maxHalfH * 0.12,
                w * 0.18,
                midY - maxHalfH * 0.05,
              )
              ..lineTo(w * 0.62, midY - maxHalfH * 0.08)
              ..close();
        drawBone(radius);

        canvas.drawCircle(
          Offset(w * 0.65, midY - maxHalfH * 0.32),
          3.5,
          dotPaint,
        ); // Lateral epicondyle
        canvas.drawCircle(
          Offset(w * 0.64, midY + maxHalfH * 0.32),
          3.5,
          dotPaint,
        ); // Olecranon
        canvas.drawCircle(Offset(w * 0.14, midY), 3.5, dotPaint); // Distal end

      case DiagramFamily.lowerLimbOrthotic:
        // Tibia + fibula + ankle malleoli + foot silhouette profile
        final Path tibia =
            Path()
              ..moveTo(w * 0.88, midY - maxHalfH * 0.20)
              ..lineTo(w * 0.28, midY - maxHalfH * 0.18)
              ..lineTo(w * 0.25, midY - maxHalfH * 0.28)
              ..lineTo(w * 0.22, midY + maxHalfH * 0.18)
              ..lineTo(w * 0.88, midY + maxHalfH * 0.20)
              ..close();
        drawBone(tibia);

        final Path fibula =
            Path()
              ..moveTo(w * 0.82, midY - maxHalfH * 0.36)
              ..lineTo(w * 0.24, midY - maxHalfH * 0.32)
              ..lineTo(w * 0.24, midY - maxHalfH * 0.24)
              ..lineTo(w * 0.82, midY - maxHalfH * 0.26)
              ..close();
        drawBone(fibula);

        // Simplified calcaneus & metatarsal foot arch on distal left
        final Path foot =
            Path()
              ..moveTo(w * 0.22, midY + maxHalfH * 0.22)
              ..quadraticBezierTo(
                w * 0.12,
                midY + maxHalfH * 0.34,
                w * 0.14,
                midY - maxHalfH * 0.08,
              )
              ..lineTo(w * 0.18, midY - maxHalfH * 0.42)
              ..quadraticBezierTo(
                w * 0.24,
                midY - maxHalfH * 0.44,
                w * 0.24,
                midY - maxHalfH * 0.20,
              )
              ..close();
        drawBone(foot);

        canvas.drawCircle(
          Offset(w * 0.78, midY - maxHalfH * 0.36),
          3.5,
          dotPaint,
        ); // Fibular head
        canvas.drawCircle(
          Offset(w * 0.24, midY - maxHalfH * 0.26),
          3.5,
          dotPaint,
        ); // Lateral malleolus
        canvas.drawCircle(
          Offset(w * 0.14, midY + maxHalfH * 0.12),
          3.5,
          dotPaint,
        ); // Heel / calcaneus

      case DiagramFamily.spinalOrthotic:
        // Curved ribcage arcs behind vertebral column
        final Paint ribPaint =
            Paint()
              ..color = _DiagramPalette.boneOutline.withValues(alpha: 0.42)
              ..strokeWidth = 3.2
              ..style = PaintingStyle.stroke;
        for (int i = 0; i < 6; i++) {
          final double rx = w * (0.42 + i * 0.072);
          canvas.drawArc(
            Rect.fromCenter(
              center: Offset(rx, midY),
              width: w * 0.06,
              height: maxHalfH * 1.18,
            ),
            -math.pi * 0.42,
            math.pi * 0.84,
            false,
            ribPaint,
          );
        }
        // Segmented thoracic/lumbar vertebral column along center
        for (int i = 0; i < 8; i++) {
          final double cx = w * (0.20 + i * 0.085);
          final RRect vert = RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(cx, midY),
              width: w * 0.055,
              height: maxHalfH * 0.40,
            ),
            const Radius.circular(6),
          );
          drawBone(Path()..addRRect(vert));
        }
        canvas.drawCircle(
          Offset(w * 0.21, midY + maxHalfH * 0.48),
          3.5,
          dotPaint,
        ); // Iliac crest
        canvas.drawCircle(
          Offset(w * 0.82, midY),
          3.5,
          dotPaint,
        ); // Sternal/T4 level
    }
  }

  @override
  bool shouldRepaint(covariant OttobockCircumferentialPainter oldDelegate) {
    return oldDelegate.family != family ||
        oldDelegate.stations != stations ||
        oldDelegate.activeIndex != activeIndex ||
        oldDelegate.filledIndices != filledIndices ||
        oldDelegate.isLeftSide != isLeftSide ||
        oldDelegate.isDark != isDark;
  }
}

/// Ottobock-style bilateral anterior standing longitudinal dimension diagram.
///
/// Dedicated visual layouts for:
/// - Lower limb (BK / AK / AFO-KAFO): pelvis + sound translucent leg + affected ivory skeleton
/// - Upper limb (BE / AE): torso + bilateral shoulders + sound arm + affected residual arm
/// - Spinal / Trunk (TLSO / LSO): torso + ribcage + spine + iliac crest + sternum brackets
class OttobockLongitudinalPainter extends CustomPainter {
  const OttobockLongitudinalPainter({
    required this.family,
    required this.isLeftAffected,
    required this.activeFieldIndex,
    required this.filledIndices,
    required this.isDark,
  });

  final DiagramFamily family;
  final bool isLeftAffected;
  final int? activeFieldIndex;
  final Set<int> filledIndices;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    switch (family) {
      case DiagramFamily.upperLimbProsthetic:
        _paintUpperLimb(canvas, size);
      case DiagramFamily.spinalOrthotic:
        _paintSpinal(canvas, size);
      case DiagramFamily.bkProsthetic:
      case DiagramFamily.akProsthetic:
      case DiagramFamily.lowerLimbOrthotic:
        _paintLowerLimb(canvas, size);
    }
  }

  void _drawBracket(
    Canvas canvas, {
    required int fieldIdx,
    required double x,
    required double y1,
    required double y2,
    required double tickHalf,
  }) {
    final bool active = activeFieldIndex == fieldIdx;
    final bool filled = filledIndices.contains(fieldIdx);
    final Color accentColor =
        isDark ? _DiagramPalette.activeMintDark : _DiagramPalette.activeTeal;
    final Color c =
        active
            ? accentColor
            : filled
            ? accentColor.withValues(alpha: 0.85)
            : (isDark ? const Color(0xFFD5E2DA) : _DiagramPalette.bracketLine);
    final Paint bp =
        Paint()
          ..color = c
          ..strokeWidth = active ? 2.6 : 1.7;
    canvas.drawLine(Offset(x, y1), Offset(x, y2), bp);
    canvas.drawLine(Offset(x - tickHalf, y1), Offset(x + tickHalf, y1), bp);
    canvas.drawLine(Offset(x - tickHalf, y2), Offset(x + tickHalf, y2), bp);
  }

  void _drawSideLabel(
    Canvas canvas,
    double x,
    double y,
    String label,
    bool isAffected,
  ) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color:
              isAffected
                  ? (isDark
                      ? _DiagramPalette.activeMintDark
                      : _DiagramPalette.activeTeal)
                  : (isDark
                      ? const Color(0xFF9EB5A8)
                      : const Color(0xFF47584F)),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(x - tp.width / 2, y));
  }

  void _paintLowerLimb(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double centerX = w / 2;
    final double topY = h * 0.08;
    final double hipY = h * 0.18;
    final double kneeY = h * 0.50;
    final double distalAffectedY = switch (family) {
      DiagramFamily.akProsthetic => h * 0.39,
      DiagramFamily.lowerLimbOrthotic => h * 0.88,
      _ => h * 0.71,
    };
    final double floorY = h * 0.90;

    final double leftLegX = centerX - (w * 0.09);
    final double rightLegX = centerX + (w * 0.09);
    final double soundX = isLeftAffected ? rightLegX : leftLegX;
    final double affectedX = isLeftAffected ? leftLegX : rightLegX;

    final Paint ghostPaint =
        Paint()
          ..color =
              isDark
                  ? const Color(0xFF334155).withValues(alpha: 0.40)
                  : _DiagramPalette.ghostFill;
    final Paint ghostStroke =
        Paint()
          ..color =
              isDark ? const Color(0xFF475569) : _DiagramPalette.ghostOutline
          ..strokeWidth = 1.2
          ..style = PaintingStyle.stroke;

    final RRect pelvisRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(centerX, hipY - h * 0.02),
        width: w * 0.30,
        height: h * 0.16,
      ),
      const Radius.circular(28),
    );
    canvas.drawRRect(pelvisRect, ghostPaint);
    canvas.drawRRect(pelvisRect, ghostStroke);

    // Sound side translucent limb + faint bone line
    final Paint soundLimbPaint =
        Paint()
          ..color =
              isDark
                  ? const Color(0xFF475569).withValues(alpha: 0.35)
                  : const Color(0xFFE2E8F0).withValues(alpha: 0.75)
          ..strokeWidth = w * 0.095
          ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(soundX, hipY),
      Offset(soundX, floorY - 8),
      soundLimbPaint,
    );
    final Paint faintBone =
        Paint()
          ..color = _DiagramPalette.boneOutline.withValues(alpha: 0.28)
          ..strokeWidth = w * 0.028
          ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(soundX, hipY + 8), Offset(soundX, kneeY), faintBone);
    canvas.drawLine(
      Offset(soundX, kneeY + 6),
      Offset(soundX, floorY - 12),
      faintBone,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(soundX + (isLeftAffected ? 8 : -8), floorY - 4),
        width: w * 0.11,
        height: h * 0.045,
      ),
      soundLimbPaint..strokeWidth = 2,
    );

    // Affected side ivory skeleton + residual contour
    final Paint affectedGhost =
        Paint()
          ..color =
              isDark
                  ? const Color(0xFF334155).withValues(alpha: 0.50)
                  : const Color(0xFFECE6DC).withValues(alpha: 0.45)
          ..strokeWidth = w * 0.098
          ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(affectedX, hipY),
      Offset(affectedX, distalAffectedY),
      affectedGhost,
    );

    final Paint boneFill =
        Paint()
          ..color = _DiagramPalette.boneFill
          ..strokeWidth = w * 0.036
          ..strokeCap = StrokeCap.round;
    final Paint boneOutline =
        Paint()
          ..color = _DiagramPalette.boneOutline
          ..strokeWidth = 1.4
          ..style = PaintingStyle.stroke;

    final double upperEndY =
        family == DiagramFamily.akProsthetic ? distalAffectedY - 6 : kneeY - 4;
    canvas.drawLine(
      Offset(affectedX, hipY),
      Offset(affectedX, upperEndY),
      boneFill,
    );
    canvas.drawLine(
      Offset(affectedX, hipY),
      Offset(affectedX, upperEndY),
      boneOutline,
    );
    canvas.drawCircle(
      Offset(affectedX + (isLeftAffected ? 12 : -12), hipY - 4),
      w * 0.025,
      Paint()..color = _DiagramPalette.boneFill,
    );
    canvas.drawCircle(
      Offset(affectedX + (isLeftAffected ? 12 : -12), hipY - 4),
      w * 0.025,
      boneOutline,
    );

    if (family != DiagramFamily.akProsthetic) {
      canvas.drawCircle(
        Offset(affectedX, kneeY),
        w * 0.032,
        Paint()..color = _DiagramPalette.boneFill,
      );
      canvas.drawCircle(Offset(affectedX, kneeY), w * 0.032, boneOutline);
      canvas.drawLine(
        Offset(affectedX, kneeY + 8),
        Offset(affectedX, distalAffectedY - 4),
        boneFill..strokeWidth = w * 0.028,
      );
      final double fibOffset = isLeftAffected ? -w * 0.022 : w * 0.022;
      canvas.drawLine(
        Offset(affectedX + fibOffset, kneeY + 12),
        Offset(affectedX + fibOffset, distalAffectedY - 12),
        boneOutline..strokeWidth = 3.0,
      );
      if (family == DiagramFamily.lowerLimbOrthotic) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(affectedX + (isLeftAffected ? -8 : 8), floorY - 4),
            width: w * 0.11,
            height: h * 0.045,
          ),
          Paint()..color = _DiagramPalette.boneFill,
        );
      }
    }

    final double soundOuterX = isLeftAffected ? w * 0.88 : w * 0.12;
    final double soundInnerX = isLeftAffected ? w * 0.72 : w * 0.28;
    final double affOuterX = isLeftAffected ? w * 0.12 : w * 0.88;
    final double affInnerX = isLeftAffected ? w * 0.28 : w * 0.72;

    _drawBracket(
      canvas,
      fieldIdx: 0,
      x: soundOuterX,
      y1: topY,
      y2: floorY,
      tickHalf: 16,
    );
    _drawBracket(
      canvas,
      fieldIdx: 1,
      x: soundInnerX,
      y1: kneeY,
      y2: floorY,
      tickHalf: 12,
    );
    _drawBracket(
      canvas,
      fieldIdx: 2,
      x: affOuterX,
      y1: topY,
      y2: distalAffectedY,
      tickHalf: 16,
    );
    _drawBracket(
      canvas,
      fieldIdx: 3,
      x: affInnerX,
      y1: family == DiagramFamily.akProsthetic ? hipY : kneeY,
      y2: distalAffectedY,
      tickHalf: 12,
    );

    _drawSideLabel(
      canvas,
      soundX,
      h - 16,
      isLeftAffected ? 'Sound (R)' : 'Sound (L)',
      false,
    );
    _drawSideLabel(
      canvas,
      affectedX,
      h - 16,
      isLeftAffected ? 'Affected (L)' : 'Affected (R)',
      true,
    );
  }

  void _paintUpperLimb(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double cx = w / 2;
    final double shoulderY = h * 0.22;
    final double elbowY = h * 0.50;
    final double wristY = h * 0.78;
    final double distalAffectedY = h * 0.64;

    final double leftArmX = cx - w * 0.18;
    final double rightArmX = cx + w * 0.18;
    final double soundX = isLeftAffected ? rightArmX : leftArmX;
    final double affectedX = isLeftAffected ? leftArmX : rightArmX;

    // Torso silhouette + head circle
    final Paint ghostFill =
        Paint()
          ..color =
              isDark
                  ? const Color(0xFF334155).withValues(alpha: 0.42)
                  : _DiagramPalette.ghostFill;
    final Paint ghostStroke =
        Paint()
          ..color =
              isDark ? const Color(0xFF475569) : _DiagramPalette.ghostOutline
          ..strokeWidth = 1.2
          ..style = PaintingStyle.stroke;

    canvas.drawCircle(Offset(cx, h * 0.11), h * 0.065, ghostFill);
    canvas.drawCircle(Offset(cx, h * 0.11), h * 0.065, ghostStroke);
    final RRect torso = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, h * 0.45),
        width: w * 0.28,
        height: h * 0.50,
      ),
      const Radius.circular(24),
    );
    canvas.drawRRect(torso, ghostFill);
    canvas.drawRRect(torso, ghostStroke);

    // Sound arm (translucent full arm + hand)
    final Paint soundPaint =
        Paint()
          ..color =
              isDark
                  ? const Color(0xFF475569).withValues(alpha: 0.38)
                  : const Color(0xFFE2E8F0).withValues(alpha: 0.80)
          ..strokeWidth = w * 0.075
          ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(soundX, shoulderY),
      Offset(soundX, wristY),
      soundPaint,
    );
    canvas.drawCircle(Offset(soundX, wristY + 10), w * 0.032, soundPaint);

    // Affected arm (ivory humerus + elbow + radius/ulna residual)
    final Paint boneFill =
        Paint()
          ..color = _DiagramPalette.boneFill
          ..strokeWidth = w * 0.030
          ..strokeCap = StrokeCap.round;
    final Paint boneOutline =
        Paint()
          ..color = _DiagramPalette.boneOutline
          ..strokeWidth = 1.3
          ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(affectedX, shoulderY),
      Offset(affectedX, distalAffectedY),
      Paint()
        ..color =
            isDark
                ? const Color(0xFF334155).withValues(alpha: 0.50)
                : const Color(0xFFECE6DC).withValues(alpha: 0.50)
        ..strokeWidth = w * 0.078
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(affectedX, shoulderY),
      Offset(affectedX, elbowY - 4),
      boneFill,
    );
    canvas.drawCircle(
      Offset(affectedX, elbowY),
      w * 0.025,
      Paint()..color = _DiagramPalette.boneFill,
    );
    canvas.drawCircle(Offset(affectedX, elbowY), w * 0.025, boneOutline);
    canvas.drawLine(
      Offset(affectedX - 3, elbowY + 5),
      Offset(affectedX - 3, distalAffectedY),
      boneOutline..strokeWidth = 2.6,
    );
    canvas.drawLine(
      Offset(affectedX + 3, elbowY + 5),
      Offset(affectedX + 3, distalAffectedY),
      boneOutline..strokeWidth = 2.6,
    );

    final double soundOuterX = isLeftAffected ? w * 0.90 : w * 0.10;
    final double soundInnerX = isLeftAffected ? w * 0.78 : w * 0.22;
    final double affOuterX = isLeftAffected ? w * 0.10 : w * 0.90;
    final double affInnerX = isLeftAffected ? w * 0.22 : w * 0.78;

    _drawBracket(
      canvas,
      fieldIdx: 0,
      x: soundOuterX,
      y1: shoulderY,
      y2: wristY + 14,
      tickHalf: 14,
    );
    _drawBracket(
      canvas,
      fieldIdx: 1,
      x: soundInnerX,
      y1: elbowY,
      y2: wristY,
      tickHalf: 11,
    );
    _drawBracket(
      canvas,
      fieldIdx: 2,
      x: affOuterX,
      y1: shoulderY,
      y2: distalAffectedY,
      tickHalf: 14,
    );
    _drawBracket(
      canvas,
      fieldIdx: 3,
      x: affInnerX,
      y1: elbowY,
      y2: distalAffectedY,
      tickHalf: 11,
    );

    _drawSideLabel(
      canvas,
      soundX,
      h - 16,
      isLeftAffected ? 'Sound (R)' : 'Sound (L)',
      false,
    );
    _drawSideLabel(
      canvas,
      affectedX,
      h - 16,
      isLeftAffected ? 'Affected (L)' : 'Affected (R)',
      true,
    );
  }

  void _paintSpinal(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double cx = w / 2;
    final double c7Y = h * 0.16;
    final double axillaY = h * 0.28;
    final double iliacY = h * 0.68;
    final double pubisY = h * 0.80;

    // Torso outline
    final Paint ghostFill =
        Paint()
          ..color =
              isDark
                  ? const Color(0xFF334155).withValues(alpha: 0.42)
                  : _DiagramPalette.ghostFill;
    final Paint ghostStroke =
        Paint()
          ..color =
              isDark ? const Color(0xFF475569) : _DiagramPalette.ghostOutline
          ..strokeWidth = 1.4
          ..style = PaintingStyle.stroke;

    final RRect trunk = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, h * 0.48),
        width: w * 0.36,
        height: h * 0.64,
      ),
      const Radius.circular(30),
    );
    canvas.drawRRect(trunk, ghostFill);
    canvas.drawRRect(trunk, ghostStroke);

    // Ribcage horizontal curves
    final Paint ribPaint =
        Paint()
          ..color = _DiagramPalette.boneOutline.withValues(alpha: 0.48)
          ..strokeWidth = 2.6
          ..style = PaintingStyle.stroke;
    for (int i = 0; i < 6; i++) {
      final double ry = h * (0.28 + i * 0.055);
      canvas.drawArc(
        Rect.fromCenter(center: Offset(cx, ry), width: w * 0.28, height: 16),
        0,
        math.pi,
        false,
        ribPaint,
      );
    }

    // Vertebral column down centerline
    final Paint vertFill = Paint()..color = _DiagramPalette.boneFill;
    final Paint vertStroke =
        Paint()
          ..color = _DiagramPalette.boneOutline
          ..strokeWidth = 1.0
          ..style = PaintingStyle.stroke;
    for (int i = 0; i < 10; i++) {
      final RRect v = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * (0.18 + i * 0.056)),
          width: w * 0.06,
          height: h * 0.04,
        ),
        const Radius.circular(4),
      );
      canvas.drawRRect(v, vertFill);
      canvas.drawRRect(v, vertStroke);
    }

    // Bilateral iliac crest markers
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - w * 0.11, iliacY + 10),
        width: w * 0.12,
        height: h * 0.10,
      ),
      vertFill,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + w * 0.11, iliacY + 10),
        width: w * 0.12,
        height: h * 0.10,
      ),
      vertFill,
    );

    _drawBracket(
      canvas,
      fieldIdx: 0,
      x: w * 0.14,
      y1: c7Y,
      y2: pubisY,
      tickHalf: 14,
    );
    _drawBracket(
      canvas,
      fieldIdx: 1,
      x: w * 0.25,
      y1: axillaY,
      y2: iliacY,
      tickHalf: 11,
    );
    _drawBracket(
      canvas,
      fieldIdx: 2,
      x: w * 0.86,
      y1: c7Y,
      y2: pubisY,
      tickHalf: 14,
    );
    _drawBracket(
      canvas,
      fieldIdx: 3,
      x: w * 0.75,
      y1: axillaY + 12,
      y2: pubisY,
      tickHalf: 11,
    );

    _drawSideLabel(canvas, w * 0.20, h - 16, 'Anterior', false);
    _drawSideLabel(canvas, w * 0.80, h - 16, 'Posterior', true);
  }

  @override
  bool shouldRepaint(covariant OttobockLongitudinalPainter oldDelegate) {
    return oldDelegate.family != family ||
        oldDelegate.isLeftAffected != isLeftAffected ||
        oldDelegate.activeFieldIndex != activeFieldIndex ||
        oldDelegate.filledIndices != filledIndices ||
        oldDelegate.isDark != isDark;
  }
}
