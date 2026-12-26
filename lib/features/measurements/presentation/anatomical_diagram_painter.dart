import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/anatomical_bone_renderer.dart';
import '../domain/anatomical_diagram_models.dart';

/// Shared vendor-neutral clinical illustration palette.
class _DiagramPalette {
  static const Color boneOutline = Color(0xFF7E705D);
  static const Color meshLine = Color(0xFF475569);
  static const Color activeForest = Color(0xFF205641);
  static const Color activeMintDark = Color(0xFF2BD9A8);
  static const Color landmarkDot = Color(0xFF172821);
  static const Color bracketLine = Color(0xFF203A31);
}

/// High-detail anatomical horizontal wireframe + sculpted osteological
/// circumferential measurement diagram.
///
/// Renders natural internal bone silhouettes inside a translucent contoured
/// wireframe envelope across all 5 clinical families (BK, AK, Upper Limb,
/// AFO/KAFO, and Spinal/Trunk), with vertical callout stems dropping straight
/// down to align pixel-for-pixel with the pill input row below.
class AnatomicalCircumferentialPainter extends CustomPainter {
  const AnatomicalCircumferentialPainter({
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

    // 1. Soft sculpted anatomical soft-tissue envelope under the wireframe
    final Path silhouette = _buildSilhouettePath(w, limbMidY, maxHalfH);
    NaturalBoneRenderer.drawSculptedTissue(
      canvas,
      silhouette,
      bounds: silhouette.getBounds(),
      isDark: isDark,
      vertical: false,
    );

    // 2. Sculpted osteological internal bones
    _paintInternalAnatomy(canvas, w, limbMidY, maxHalfH);

    // 3. Curved translucent circumferential measurement wireframe mesh
    _paintWireframeMesh(canvas, w, limbMidY, maxHalfH, silhouette);

    canvas.restore();

    // 4. Crisp vertical callout stems dropping straight down to pill inputs.
    final Color accentColor =
        isDark ? _DiagramPalette.activeMintDark : _DiagramPalette.activeForest;
    final Color stemBase =
        isDark ? const Color(0xFF9EB5A8) : _DiagramPalette.bracketLine;
    final Color idleRing =
        isDark
            ? Colors.white.withValues(alpha: 0.32)
            : _DiagramPalette.meshLine.withValues(alpha: 0.42);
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
        ..strokeWidth = isActive ? 2.8 : (isFilled ? 1.8 : 1.05);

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
          return maxHalfH * 0.65 * math.sqrt(math.max(0.06, 1.0 - u * u));
        }
        // Subtle patellar convexity + gastrocnemius calf belly tapering distally
        final double calfBelly =
            0.09 * math.sin(((tFromProximal - 0.18).clamp(0.0, 1.0)) * math.pi);
        return maxHalfH * (0.96 - (0.31 * tFromProximal) + calfBelly);
      case DiagramFamily.akProsthetic:
        if (tFromProximal > 0.86) {
          final double u = ((tFromProximal - 0.86) / 0.14).clamp(0.0, 1.0);
          return maxHalfH * 0.58 * math.sqrt(math.max(0.06, 1.0 - u * u));
        }
        // Quadriceps/hamstring proximal fullness tapering naturally to distal femur
        final double quadCurve = 0.06 * math.sin(tFromProximal * math.pi);
        return maxHalfH * (1.03 - (0.46 * tFromProximal) + quadCurve);
      case DiagramFamily.upperLimbProsthetic:
        if (tFromProximal > 0.86) {
          final double u = ((tFromProximal - 0.86) / 0.14).clamp(0.0, 1.0);
          return maxHalfH * 0.55 * math.sqrt(math.max(0.06, 1.0 - u * u));
        }
        // Biceps/brachioradialis contour
        return maxHalfH *
            (0.86 -
                (0.28 * tFromProximal) +
                0.08 * math.sin(tFromProximal * math.pi * 1.15));
      case DiagramFamily.lowerLimbOrthotic:
        // Gastrocnemius fullness -> Achilles tendon narrowing -> ankle malleoli
        final double calf =
            0.12 * math.sin(((tFromProximal * 1.25).clamp(0.0, 1.0)) * math.pi);
        return maxHalfH * (0.86 - (0.30 * tFromProximal) + calf);
      case DiagramFamily.spinalOrthotic:
        // Thoracic ribcage -> natural waist indentation -> iliac crest flare
        return maxHalfH *
            (0.84 + 0.14 * math.cos((tFromProximal - 0.15) * math.pi * 2.1));
    }
  }

  Path _buildSilhouettePath(double w, double midY, double maxHalfH) {
    final Path path = Path();
    const int samples = 44;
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
              .withValues(alpha: 0.22)
          ..strokeWidth = 0.8
          ..style = PaintingStyle.stroke;

    const List<double> fracLevels = <double>[-0.82, -0.45, 0.0, 0.45, 0.82];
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

    const int ringCount = 14;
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
            .withValues(alpha: 0.50)
        ..strokeWidth = 1.2
        ..style = PaintingStyle.stroke,
    );
  }

  void _paintInternalAnatomy(
    Canvas canvas,
    double w,
    double midY,
    double maxHalfH,
  ) {
    final Paint dotPaint = Paint()..color = _DiagramPalette.landmarkDot;

    switch (family) {
      case DiagramFamily.bkProsthetic:
        // Sculpted distal femur condyles + hyaline cartilage
        AnatomicalBonePaths.drawHorizontalDistalFemur(
          canvas,
          proximalX: w * 0.90,
          jointX: w * 0.67,
          midY: midY,
          maxHalfH: maxHalfH,
          isDark: isDark,
        );
        // Sculpted tibia with tibial tuberosity & anterior crest
        AnatomicalBonePaths.drawHorizontalTibia(
          canvas,
          proximalX: w * 0.64,
          distalX: w * 0.16,
          midY: midY,
          maxHalfH: maxHalfH,
          isDark: isDark,
          truncated: true,
        );
        // Slender fibula with bulbous head & narrow neck
        AnatomicalBonePaths.drawHorizontalFibula(
          canvas,
          proximalX: w * 0.58,
          distalX: w * 0.20,
          y: midY - maxHalfH * 0.36,
          maxHalfH: maxHalfH,
          isDark: isDark,
        );
        // Sesamoid patella
        AnatomicalBonePaths.drawPatella(
          canvas,
          center: Offset(w * 0.66, midY - maxHalfH * 0.44),
          radius: maxHalfH * 0.135,
          isDark: isDark,
        );

        canvas.drawCircle(
          Offset(w * 0.66, midY + maxHalfH * 0.02),
          3.4,
          dotPaint,
        ); // MPT
        canvas.drawCircle(
          Offset(w * 0.55, midY - maxHalfH * 0.48),
          3.4,
          dotPaint,
        ); // Fibular head
        canvas.drawCircle(
          Offset(w * 0.13, midY + maxHalfH * 0.01),
          3.4,
          dotPaint,
        ); // Distal end

      case DiagramFamily.akProsthetic:
        // Sculpted hemipelvis acetabular cup
        final Path hemipelvis =
            Path()
              ..moveTo(w * 0.90, midY - maxHalfH * 0.62)
              ..cubicTo(
                w * 0.78,
                midY - maxHalfH * 0.58,
                w * 0.75,
                midY - maxHalfH * 0.14,
                w * 0.78,
                midY + maxHalfH * 0.20,
              )
              ..cubicTo(
                w * 0.80,
                midY + maxHalfH * 0.48,
                w * 0.85,
                midY + maxHalfH * 0.56,
                w * 0.90,
                midY + maxHalfH * 0.50,
              )
              ..close();
        NaturalBoneRenderer.drawNaturalBone(
          canvas,
          hemipelvis,
          bounds: hemipelvis.getBounds(),
          isDark: isDark,
          vertical: false,
        );
        NaturalBoneRenderer.drawArticularCartilage(
          canvas,
          Offset(w * 0.79, midY - maxHalfH * 0.22),
          w * 0.03,
          maxHalfH * 0.20,
          isDark: isDark,
        );
        AnatomicalBonePaths.drawHorizontalProximalFemur(
          canvas,
          headX: w * 0.80,
          distalX: w * 0.17,
          midY: midY,
          maxHalfH: maxHalfH,
          isDark: isDark,
        );

        canvas.drawCircle(
          Offset(w * 0.78, midY + maxHalfH * 0.38),
          3.4,
          dotPaint,
        ); // Ischial tuberosity
        canvas.drawCircle(
          Offset(w * 0.69, midY - maxHalfH * 0.42),
          3.4,
          dotPaint,
        ); // Greater trochanter
        canvas.drawCircle(Offset(w * 0.14, midY), 3.4, dotPaint); // Distal end

      case DiagramFamily.upperLimbProsthetic:
        // Sculpted distal humerus + trochlea/epicondyles
        final Path humerus =
            Path()
              ..moveTo(w * 0.90, midY - maxHalfH * 0.20)
              ..quadraticBezierTo(
                w * 0.75,
                midY - maxHalfH * 0.22,
                w * 0.67,
                midY - maxHalfH * 0.36,
              )
              ..cubicTo(
                w * 0.61,
                midY - maxHalfH * 0.10,
                w * 0.61,
                midY + maxHalfH * 0.18,
                w * 0.67,
                midY + maxHalfH * 0.36,
              )
              ..quadraticBezierTo(
                w * 0.76,
                midY + maxHalfH * 0.22,
                w * 0.90,
                midY + maxHalfH * 0.20,
              )
              ..close();
        NaturalBoneRenderer.drawArticularCartilage(
          canvas,
          Offset(w * 0.64, midY),
          w * 0.025,
          maxHalfH * 0.32,
          isDark: isDark,
        );
        NaturalBoneRenderer.drawNaturalBone(
          canvas,
          humerus,
          bounds: humerus.getBounds(),
          isDark: isDark,
          vertical: false,
        );

        // Hooked olecranon ulna
        final Path ulna =
            Path()
              ..moveTo(w * 0.65, midY + maxHalfH * 0.08)
              ..cubicTo(
                w * 0.62,
                midY + maxHalfH * 0.04,
                w * 0.56,
                midY + maxHalfH * 0.10,
                w * 0.44,
                midY + maxHalfH * 0.11,
              )
              ..lineTo(w * 0.17, midY + maxHalfH * 0.09)
              ..quadraticBezierTo(
                w * 0.14,
                midY + maxHalfH * 0.16,
                w * 0.17,
                midY + maxHalfH * 0.22,
              )
              ..lineTo(w * 0.56, midY + maxHalfH * 0.26)
              ..quadraticBezierTo(
                w * 0.64,
                midY + maxHalfH * 0.35,
                w * 0.66,
                midY + maxHalfH * 0.22,
              )
              ..close();
        NaturalBoneRenderer.drawNaturalBone(
          canvas,
          ulna,
          bounds: ulna.getBounds(),
          isDark: isDark,
          vertical: false,
        );

        // Discoid-head radius
        final Path radius =
            Path()
              ..moveTo(w * 0.62, midY - maxHalfH * 0.24)
              ..quadraticBezierTo(
                w * 0.58,
                midY - maxHalfH * 0.14,
                w * 0.46,
                midY - maxHalfH * 0.16,
              )
              ..lineTo(w * 0.18, midY - maxHalfH * 0.17)
              ..quadraticBezierTo(
                w * 0.15,
                midY - maxHalfH * 0.11,
                w * 0.18,
                midY - maxHalfH * 0.05,
              )
              ..lineTo(w * 0.56, midY - maxHalfH * 0.07)
              ..quadraticBezierTo(
                w * 0.62,
                midY - maxHalfH * 0.06,
                w * 0.62,
                midY - maxHalfH * 0.24,
              )
              ..close();
        NaturalBoneRenderer.drawNaturalBone(
          canvas,
          radius,
          bounds: radius.getBounds(),
          isDark: isDark,
          vertical: false,
        );

        canvas.drawCircle(
          Offset(w * 0.65, midY - maxHalfH * 0.32),
          3.4,
          dotPaint,
        ); // Lateral epicondyle
        canvas.drawCircle(
          Offset(w * 0.64, midY + maxHalfH * 0.31),
          3.4,
          dotPaint,
        ); // Olecranon
        canvas.drawCircle(Offset(w * 0.14, midY), 3.4, dotPaint); // Distal end

      case DiagramFamily.lowerLimbOrthotic:
        AnatomicalBonePaths.drawHorizontalTibia(
          canvas,
          proximalX: w * 0.88,
          distalX: w * 0.24,
          midY: midY + maxHalfH * 0.04,
          maxHalfH: maxHalfH,
          isDark: isDark,
          truncated: false,
        );
        AnatomicalBonePaths.drawHorizontalFibula(
          canvas,
          proximalX: w * 0.82,
          distalX: w * 0.24,
          y: midY - maxHalfH * 0.26,
          maxHalfH: maxHalfH,
          isDark: isDark,
        );
        AnatomicalBonePaths.drawNaturalFootProfile(
          canvas,
          ankleCenter: Offset(w * 0.19, midY - maxHalfH * 0.06),
          length: w * 0.12,
          height: maxHalfH * 0.72,
          isDark: isDark,
        );
        canvas.drawCircle(
          Offset(w * 0.78, midY - maxHalfH * 0.35),
          3.4,
          dotPaint,
        ); // Fibular head
        canvas.drawCircle(
          Offset(w * 0.24, midY - maxHalfH * 0.26),
          3.4,
          dotPaint,
        ); // Lateral malleolus
        canvas.drawCircle(
          Offset(w * 0.14, midY + maxHalfH * 0.14),
          3.4,
          dotPaint,
        ); // Calcaneus / heel

      case DiagramFamily.spinalOrthotic:
        // Curved ribcage arcs behind vertebral column
        final Paint ribPaint =
            Paint()
              ..color = _DiagramPalette.boneOutline.withValues(alpha: 0.45)
              ..strokeWidth = 3.0
              ..strokeCap = StrokeCap.round
              ..style = PaintingStyle.stroke;
        for (int i = 0; i < 6; i++) {
          final double rx = w * (0.42 + i * 0.072);
          canvas.drawArc(
            Rect.fromCenter(
              center: Offset(rx, midY),
              width: w * 0.065,
              height: maxHalfH * 1.24,
            ),
            -math.pi * 0.42,
            math.pi * 0.84,
            false,
            ribPaint,
          );
        }
        // Articulated waisted vertebrae with intervertebral discs
        for (int i = 0; i < 8; i++) {
          final double cx = w * (0.20 + i * 0.085);
          AnatomicalBonePaths.drawNaturalVertebra(
            canvas,
            center: Offset(cx, midY),
            width: w * 0.056,
            height: maxHalfH * 0.36,
            isDark: isDark,
          );
        }
        canvas.drawCircle(
          Offset(w * 0.21, midY + maxHalfH * 0.48),
          3.4,
          dotPaint,
        ); // Iliac crest
        canvas.drawCircle(
          Offset(w * 0.82, midY),
          3.4,
          dotPaint,
        ); // Sternal / T4 level
    }
  }

  @override
  bool shouldRepaint(covariant AnatomicalCircumferentialPainter oldDelegate) {
    return oldDelegate.family != family ||
        oldDelegate.stations != stations ||
        oldDelegate.activeIndex != activeIndex ||
        oldDelegate.filledIndices != filledIndices ||
        oldDelegate.isLeftSide != isLeftSide ||
        oldDelegate.isDark != isDark;
  }
}

/// Bilateral anterior standing anatomical longitudinal dimension diagram.
///
/// Features natural osteological bones (pelvis with obturator foramina,
/// femoral head/neck/trochanters/condyles, patella, tibia/fibula, humerus,
/// radius/ulna, articulated spine/ribcage) inside sculpted soft-tissue contours.
class AnatomicalLongitudinalPainter extends CustomPainter {
  const AnatomicalLongitudinalPainter({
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
        isDark ? _DiagramPalette.activeMintDark : _DiagramPalette.activeForest;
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
                      : _DiagramPalette.activeForest)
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
    final double hipY = h * 0.20;
    final double kneeY = h * 0.52;
    final double distalAffectedY = switch (family) {
      DiagramFamily.akProsthetic => h * 0.41,
      DiagramFamily.lowerLimbOrthotic => h * 0.88,
      _ => h * 0.72,
    };
    final double floorY = h * 0.90;

    final double legOffset = math.min(w * 0.095, 38.0);
    final double thighHalfW = math.min(w * 0.068, 25.0);
    final double shaftW = math.min(w * 0.032, 11.5);

    final double leftLegX = centerX - legOffset;
    final double rightLegX = centerX + legOffset;
    final double soundX = isLeftAffected ? rightLegX : leftLegX;
    final double affectedX = isLeftAffected ? leftLegX : rightLegX;
    final bool soundIsLateralLeft = !isLeftAffected;
    final bool affectedIsLateralLeft = isLeftAffected;

    // 1. Sculpted translucent sound leg contour + subtle osteological skeleton
    final Path soundContour =
        AnatomicalBonePaths.buildNaturalStandingLegContour(
          centerX: soundX,
          hipY: hipY,
          kneeY: kneeY,
          distalY: floorY - 6,
          thighHalfW: thighHalfW,
          isLateralLeft: soundIsLateralLeft,
          truncated: false,
        );
    NaturalBoneRenderer.drawSculptedTissue(
      canvas,
      soundContour,
      bounds: soundContour.getBounds(),
      isDark: isDark,
      vertical: true,
      isGhost: true,
    );

    AnatomicalBonePaths.drawVerticalFemur(
      canvas,
      hipX: soundX + (soundIsLateralLeft ? 5 : -5),
      hipY: hipY,
      kneeX: soundX,
      kneeY: kneeY - 2,
      shaftWidth: shaftW * 0.92,
      isLateralLeft: soundIsLateralLeft,
      isDark: isDark,
      opacity: 0.34,
    );
    AnatomicalBonePaths.drawVerticalTibia(
      canvas,
      kneeX: soundX,
      kneeY: kneeY + 3,
      distalY: floorY - 12,
      shaftWidth: shaftW * 0.9,
      isLateralLeft: soundIsLateralLeft,
      isDark: isDark,
      opacity: 0.32,
    );
    AnatomicalBonePaths.drawVerticalFibula(
      canvas,
      fibX: soundX + (soundIsLateralLeft ? -shaftW * 0.95 : shaftW * 0.95),
      headY: kneeY + 8,
      distalY: floorY - 10,
      shaftWidth: shaftW * 0.9,
      isLateralLeft: soundIsLateralLeft,
      isDark: isDark,
      opacity: 0.30,
    );

    // 2. Sculpted affected leg contour
    final bool isTruncated = family != DiagramFamily.lowerLimbOrthotic;
    final Path affectedContour =
        AnatomicalBonePaths.buildNaturalStandingLegContour(
          centerX: affectedX,
          hipY: hipY,
          kneeY: kneeY,
          distalY:
              family == DiagramFamily.lowerLimbOrthotic
                  ? floorY - 6
                  : distalAffectedY,
          thighHalfW: thighHalfW,
          isLateralLeft: affectedIsLateralLeft,
          truncated: isTruncated,
        );
    NaturalBoneRenderer.drawSculptedTissue(
      canvas,
      affectedContour,
      bounds: affectedContour.getBounds(),
      isDark: isDark,
      vertical: true,
    );

    // 3. Natural bilateral pelvis uniting both hip joints
    AnatomicalBonePaths.drawNaturalPelvis(
      canvas,
      center: Offset(centerX, hipY - h * 0.03),
      width: math.min(w * 0.34, 134.0),
      height: h * 0.16,
      isDark: isDark,
      opacity: 0.94,
    );

    // 4. Crisp natural osteological bones on the affected side
    AnatomicalBonePaths.drawVerticalFemur(
      canvas,
      hipX: affectedX + (affectedIsLateralLeft ? 5 : -5),
      hipY: hipY,
      kneeX: affectedX,
      kneeY:
          family == DiagramFamily.akProsthetic
              ? distalAffectedY - 4
              : kneeY - 2,
      shaftWidth: shaftW,
      isLateralLeft: affectedIsLateralLeft,
      isDark: isDark,
      truncated: family == DiagramFamily.akProsthetic,
    );

    if (family != DiagramFamily.akProsthetic) {
      AnatomicalBonePaths.drawPatella(
        canvas,
        center: Offset(affectedX, kneeY - 3),
        radius: shaftW * 0.68,
        isDark: isDark,
      );
      AnatomicalBonePaths.drawVerticalTibia(
        canvas,
        kneeX: affectedX,
        kneeY: kneeY + 4,
        distalY:
            family == DiagramFamily.lowerLimbOrthotic
                ? floorY - 12
                : distalAffectedY - 4,
        shaftWidth: shaftW,
        isLateralLeft: affectedIsLateralLeft,
        isDark: isDark,
        truncated: family == DiagramFamily.bkProsthetic,
      );
      AnatomicalBonePaths.drawVerticalFibula(
        canvas,
        fibX:
            affectedX +
            (affectedIsLateralLeft ? -shaftW * 0.98 : shaftW * 0.98),
        headY: kneeY + 8,
        distalY:
            family == DiagramFamily.lowerLimbOrthotic
                ? floorY - 10
                : distalAffectedY - 10,
        shaftWidth: shaftW,
        isLateralLeft: affectedIsLateralLeft,
        isDark: isDark,
        truncated: family == DiagramFamily.bkProsthetic,
      );
    }

    // 5. Crisp I-beam measurement brackets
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
      tickHalf: 15,
    );
    _drawBracket(
      canvas,
      fieldIdx: 1,
      x: soundInnerX,
      y1: kneeY,
      y2: floorY,
      tickHalf: 11,
    );
    _drawBracket(
      canvas,
      fieldIdx: 2,
      x: affOuterX,
      y1: topY,
      y2: distalAffectedY,
      tickHalf: 15,
    );
    _drawBracket(
      canvas,
      fieldIdx: 3,
      x: affInnerX,
      y1: family == DiagramFamily.akProsthetic ? hipY : kneeY,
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

  void _paintUpperLimb(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double cx = w / 2;
    final double shoulderY = h * 0.24;
    final double elbowY = h * 0.50;
    final double wristY = h * 0.76;
    final double distalAffectedY = h * 0.64;

    final double armOffset = math.min(w * 0.175, 68.0);
    final double leftArmX = cx - armOffset;
    final double rightArmX = cx + armOffset;
    final double soundX = isLeftAffected ? rightArmX : leftArmX;
    final double affectedX = isLeftAffected ? leftArmX : rightArmX;

    // Head + sculpted natural torso contour
    final Path headPath =
        Path()..addOval(
          Rect.fromCenter(
            center: Offset(cx, h * 0.12),
            width: h * 0.12,
            height: h * 0.14,
          ),
        );
    NaturalBoneRenderer.drawSculptedTissue(
      canvas,
      headPath,
      bounds: headPath.getBounds(),
      isDark: isDark,
      vertical: true,
      isGhost: true,
    );
    final Path torso = AnatomicalBonePaths.buildNaturalTorsoContour(
      centerX: cx,
      topY: h * 0.20,
      bottomY: h * 0.72,
      shoulderHalfW: math.min(w * 0.14, 56.0),
    );
    NaturalBoneRenderer.drawSculptedTissue(
      canvas,
      torso,
      bounds: torso.getBounds(),
      isDark: isDark,
      vertical: true,
      isGhost: true,
    );

    // Sound arm sculpted translucent silhouette
    final Path soundArm =
        Path()
          ..moveTo(soundX - 10, shoulderY - 6)
          ..quadraticBezierTo(soundX - 13, elbowY, soundX - 7, wristY)
          ..quadraticBezierTo(soundX, wristY + 18, soundX + 7, wristY)
          ..quadraticBezierTo(soundX + 13, elbowY, soundX + 10, shoulderY - 6)
          ..close();
    NaturalBoneRenderer.drawSculptedTissue(
      canvas,
      soundArm,
      bounds: soundArm.getBounds(),
      isDark: isDark,
      vertical: true,
      isGhost: true,
    );

    // Affected arm sculpted silhouette + natural humerus, elbow, radius & ulna
    final Path affectedArm =
        Path()
          ..moveTo(affectedX - 11, shoulderY - 6)
          ..quadraticBezierTo(
            affectedX - 13,
            elbowY,
            affectedX - 9,
            distalAffectedY - 6,
          )
          ..quadraticBezierTo(
            affectedX,
            distalAffectedY + 12,
            affectedX + 9,
            distalAffectedY - 6,
          )
          ..quadraticBezierTo(
            affectedX + 13,
            elbowY,
            affectedX + 11,
            shoulderY - 6,
          )
          ..close();
    NaturalBoneRenderer.drawSculptedTissue(
      canvas,
      affectedArm,
      bounds: affectedArm.getBounds(),
      isDark: isDark,
      vertical: true,
    );

    // Clavicle line
    final Path clavicle =
        Path()
          ..moveTo(cx - armOffset * 0.85, shoulderY - 2)
          ..quadraticBezierTo(
            cx,
            shoulderY + 6,
            cx + armOffset * 0.85,
            shoulderY - 2,
          );
    NaturalBoneRenderer.drawNaturalBone(
      canvas,
      Path()..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            clavicle.getBounds().left,
            shoulderY - 4,
            clavicle.getBounds().right,
            shoulderY + 2,
          ),
          const Radius.circular(3),
        ),
      ),
      bounds: Rect.fromLTRB(
        clavicle.getBounds().left,
        shoulderY - 4,
        clavicle.getBounds().right,
        shoulderY + 2,
      ),
      isDark: isDark,
      vertical: false,
      opacity: 0.7,
    );

    // Natural humerus
    final Path humerus =
        Path()
          ..moveTo(affectedX - 5, shoulderY)
          ..quadraticBezierTo(
            affectedX - 3.5,
            (shoulderY + elbowY) / 2,
            affectedX - 7,
            elbowY - 4,
          )
          ..quadraticBezierTo(affectedX, elbowY + 5, affectedX + 7, elbowY - 4)
          ..quadraticBezierTo(
            affectedX + 3.5,
            (shoulderY + elbowY) / 2,
            affectedX + 5,
            shoulderY,
          )
          ..quadraticBezierTo(
            affectedX,
            shoulderY - 10,
            affectedX - 5,
            shoulderY,
          )
          ..close();
    NaturalBoneRenderer.drawNaturalBone(
      canvas,
      humerus,
      bounds: humerus.getBounds(),
      isDark: isDark,
      vertical: true,
    );

    // Twin radius & ulna residual forearm bones
    final Path ulna =
        Path()..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              affectedX - 6,
              elbowY + 3,
              affectedX - 1.5,
              distalAffectedY - 2,
            ),
            const Radius.circular(2.5),
          ),
        );
    final Path radius =
        Path()..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              affectedX + 1.5,
              elbowY + 4,
              affectedX + 6,
              distalAffectedY - 3,
            ),
            const Radius.circular(2.5),
          ),
        );
    NaturalBoneRenderer.drawNaturalBone(
      canvas,
      ulna,
      bounds: ulna.getBounds(),
      isDark: isDark,
      vertical: true,
    );
    NaturalBoneRenderer.drawNaturalBone(
      canvas,
      radius,
      bounds: radius.getBounds(),
      isDark: isDark,
      vertical: true,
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
    final double c7Y = h * 0.15;
    final double axillaY = h * 0.28;
    final double iliacY = h * 0.68;
    final double pubisY = h * 0.80;

    final Path torso = AnatomicalBonePaths.buildNaturalTorsoContour(
      centerX: cx,
      topY: h * 0.14,
      bottomY: h * 0.82,
      shoulderHalfW: math.min(w * 0.19, 76.0),
    );
    NaturalBoneRenderer.drawSculptedTissue(
      canvas,
      torso,
      bounds: torso.getBounds(),
      isDark: isDark,
      vertical: true,
    );

    // Paired sweeping ribcage arches
    final Paint ribPaint =
        Paint()
          ..color = (isDark
                  ? const Color(0xFFD8CCB8)
                  : _DiagramPalette.boneOutline)
              .withValues(alpha: 0.45)
          ..strokeWidth = 2.8
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;
    for (int i = 0; i < 6; i++) {
      final double ry = h * (0.26 + i * 0.052);
      final double rw = math.min(w * (0.27 - i * 0.012), 108.0);
      canvas.drawArc(
        Rect.fromCenter(center: Offset(cx, ry), width: rw, height: 18),
        0,
        math.pi,
        false,
        ribPaint,
      );
    }

    // Natural pelvis at inferior trunk base
    AnatomicalBonePaths.drawNaturalPelvis(
      canvas,
      center: Offset(cx, iliacY + h * 0.04),
      width: math.min(w * 0.30, 120.0),
      height: h * 0.16,
      isDark: isDark,
      opacity: 0.86,
    );

    // Articulated waisted vertebrae down midline
    for (int i = 0; i < 10; i++) {
      AnatomicalBonePaths.drawNaturalVertebra(
        canvas,
        center: Offset(cx, h * (0.18 + i * 0.052)),
        width: math.min(w * 0.058, 22.0),
        height: h * 0.040,
        isDark: isDark,
      );
    }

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
  bool shouldRepaint(covariant AnatomicalLongitudinalPainter oldDelegate) {
    return oldDelegate.family != family ||
        oldDelegate.isLeftAffected != isLeftAffected ||
        oldDelegate.activeFieldIndex != activeFieldIndex ||
        oldDelegate.filledIndices != filledIndices ||
        oldDelegate.isDark != isDark;
  }
}
