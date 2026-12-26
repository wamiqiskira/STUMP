import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:po_clinical_studio/features/anatomy/data/procedural_anatomy_mesh.dart';
import 'package:po_clinical_studio/features/anatomy/domain/anatomy_models.dart';
import 'package:po_clinical_studio/features/anatomy/presentation/anatomy_3d_painter.dart';
import 'package:po_clinical_studio/features/measurements/domain/anatomical_diagram_models.dart';
import 'package:po_clinical_studio/features/measurements/presentation/anatomical_diagram_painter.dart';

void main() {
  test('ProceduralAnatomyMesh provides rich 3D bones for all 8 models', () {
    for (final AnatomyModelId id in AnatomyModelId.values) {
      final bones = ProceduralAnatomyMesh.bonesFor(id);
      expect(bones, isNotEmpty, reason: 'Expected bones for $id');
    }

    final lowerNames =
        ProceduralAnatomyMesh.bonesFor(
          AnatomyModelId.lowerLimb,
        ).map((b) => b.name).toList();
    expect(lowerNames, contains('Femur'));
    expect(lowerNames, contains('Patella'));
    expect(lowerNames, contains('Tibia'));
    expect(lowerNames, contains('Fibula'));

    final upperNames =
        ProceduralAnatomyMesh.bonesFor(
          AnatomyModelId.upperLimb,
        ).map((b) => b.name).toList();
    expect(upperNames, contains('Humerus'));
    expect(upperNames, contains('Ulna'));
    expect(upperNames, contains('Radius'));

    final pelvisNames =
        ProceduralAnatomyMesh.bonesFor(
          AnatomyModelId.pelvis,
        ).map((b) => b.name).toList();
    expect(pelvisNames, contains('Iliac wing (R)'));
    expect(pelvisNames, contains('Iliac wing (L)'));

    final spineBones = ProceduralAnatomyMesh.bonesFor(AnatomyModelId.spine);
    expect(
      spineBones.where((b) => b.kind == AnatomyBoneKind.vertebra).length,
      greaterThanOrEqualTo(10),
    );
    expect(
      spineBones.where((b) => b.kind == AnatomyBoneKind.rib).length,
      greaterThanOrEqualTo(12),
    );
  });

  test(
    'Anatomical 2D painters render all 5 families in light/dark & left/right cleanly',
    () {
      for (final DiagramFamily fam in DiagramFamily.values) {
        final stations = buildCircumferenceStations(
          family: fam,
          step: StationStepPreset.oneInch,
          count: 7,
        );
        for (final bool isDark in <bool>[false, true]) {
          for (final bool isLeft in <bool>[false, true]) {
            final ui.PictureRecorder rec = ui.PictureRecorder();
            final Canvas canvas = Canvas(rec);
            AnatomicalCircumferentialPainter(
              family: fam,
              stations: stations,
              activeIndex: 1,
              filledIndices: const <int>{0, 1, 2},
              isLeftSide: isLeft,
              isDark: isDark,
            ).paint(canvas, const Size(560, 196));
            AnatomicalLongitudinalPainter(
              family: fam,
              isLeftAffected: isLeft,
              activeFieldIndex: 0,
              filledIndices: const <int>{0, 2},
              isDark: isDark,
            ).paint(canvas, const Size(360, 276));
            final ui.Picture pic = rec.endRecording();
            pic.dispose();
          }
        }
      }
    },
  );

  test(
    'Anatomy3dPainter renders all 8 models across all 3 display modes cleanly',
    () {
      for (final AnatomyModelId id in AnatomyModelId.values) {
        for (final AnatomyDisplayMode mode in AnatomyDisplayMode.values) {
          for (final bool isDark in <bool>[false, true]) {
            final ui.PictureRecorder rec = ui.PictureRecorder();
            final Canvas canvas = Canvas(rec);
            Anatomy3dPainter(
              modelId: id,
              camera: const AnatomyCameraState(yaw: 0.45, pitch: 0.18),
              landmarks: const <RenderedLandmark>[
                RenderedLandmark(
                  id: 'lm-1',
                  code: 'MPT',
                  label: 'Mid-patellar tendon',
                  position: Vec3(0.14, 0.0, 0.08),
                  laterality: 'right',
                  isHighlighted: true,
                ),
              ],
              paths: const <RenderedAnatomyPath>[],
              showLandmarks: true,
              sideFilter: 'all',
              isDark: isDark,
              displayMode: mode,
              circumferencePlaneY: 0.1,
            ).paint(canvas, const Size(420, 420));
            final ui.Picture pic = rec.endRecording();
            pic.dispose();
          }
        }
      }
    },
  );
}
