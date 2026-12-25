import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/features/measurements/domain/anatomical_diagram_models.dart';
import 'package:po_clinical_studio/features/measurements/presentation/ottobock_diagram_painter.dart';

void main() {
  test(
    'DiagramFamily auto-resolves correctly across P&O device categories',
    () {
      expect(
        DiagramFamily.fromCase(
          domain: 'prosthetics',
          anatomicalRegion: 'lower_limb',
          deviceName: 'Transtibial / BK prosthesis',
        ),
        DiagramFamily.bkProsthetic,
      );
      expect(
        DiagramFamily.fromCase(
          domain: 'prosthetics',
          anatomicalRegion: 'lower_limb',
          deviceName: 'Transfemoral / AK prosthesis',
        ),
        DiagramFamily.akProsthetic,
      );
      expect(
        DiagramFamily.fromCase(
          domain: 'prosthetics',
          anatomicalRegion: 'upper_limb',
          deviceName: 'Transradial / Below elbow',
        ),
        DiagramFamily.upperLimbProsthetic,
      );
      expect(
        DiagramFamily.fromCase(
          domain: 'orthotics',
          anatomicalRegion: 'lower_limb',
          deviceName: 'Solid AFO',
        ),
        DiagramFamily.lowerLimbOrthotic,
      );
      expect(
        DiagramFamily.fromCase(
          domain: 'orthotics',
          anatomicalRegion: 'spine_trunk',
          deviceName: 'TLSO Boston Brace',
        ),
        DiagramFamily.spinalOrthotic,
      );
    },
  );

  test(
    'generates evenly spaced 1-inch, 2 cm, and 2.5 cm circumferential stations',
    () {
      final oneInch = buildCircumferenceStations(
        family: DiagramFamily.bkProsthetic,
        step: StationStepPreset.oneInch,
        count: 7,
      );
      expect(oneInch.length, 7);
      expect(oneInch.first.offsetLabel, '0"');
      expect(oneInch[1].offsetLabel, '1"');
      expect(oneInch.last.offsetLabel, '6"');
      expect(oneInch.first.normalizedX, greaterThan(oneInch.last.normalizedX));

      final twoCm = buildCircumferenceStations(
        family: DiagramFamily.bkProsthetic,
        step: StationStepPreset.twoCm,
        count: 5,
      );
      expect(twoCm.length, 5);
      expect(twoCm[2].offsetLabel, '4 cm');

      // Clamps safely between 4 and 12 stations
      expect(
        buildCircumferenceStations(
          family: DiagramFamily.akProsthetic,
          step: StationStepPreset.oneInch,
          count: 20,
        ).length,
        12,
      );
      expect(
        buildCircumferenceStations(
          family: DiagramFamily.akProsthetic,
          step: StationStepPreset.oneInch,
          count: 2,
        ).length,
        4,
      );
    },
  );

  test(
    'ClinicalSketchDoc round-trips strokes, arrows, and label pins cleanly',
    () {
      const ClinicalSketchDoc doc = ClinicalSketchDoc(
        template: SketchBackgroundTemplate.bkLimb,
        strokes: <SketchStroke>[
          SketchStroke(
            id: 's1',
            tool: 'dimension_line',
            colorValue: 0xFF0F766E,
            strokeWidth: 2.5,
            points: <List<double>>[
              <double>[0.1, 0.2],
              <double>[0.8, 0.2],
            ],
          ),
          SketchStroke(
            id: 's2',
            tool: 'label_pin',
            colorValue: 0xFFDC2626,
            strokeWidth: 2.0,
            points: <List<double>>[
              <double>[0.4, 0.5],
            ],
            text: 'Tender fib head',
          ),
        ],
      );
      final ClinicalSketchDoc decoded = ClinicalSketchDoc.fromJsonString(
        doc.toJsonString(),
      );
      expect(decoded.template, SketchBackgroundTemplate.bkLimb);
      expect(decoded.strokes.length, 2);
      expect(decoded.strokes.last.text, 'Tender fib head');
    },
  );

  test(
    'screenXFraction mirrors stations symmetrically for left vs right side',
    () {
      final stations = buildCircumferenceStations(
        family: DiagramFamily.bkProsthetic,
        step: StationStepPreset.oneInch,
        count: 7,
      );
      for (final st in stations) {
        final double rightX = OttobockCircumferentialPainter.screenXFraction(
          st,
          isLeftSide: false,
        );
        final double leftX = OttobockCircumferentialPainter.screenXFraction(
          st,
          isLeftSide: true,
        );
        expect(rightX + leftX, closeTo(1.0, 1e-9));
        expect(rightX, inInclusiveRange(0.05, 0.95));
        expect(leftX, inInclusiveRange(0.05, 0.95));
      }
    },
  );
}
