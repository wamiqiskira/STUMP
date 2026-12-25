import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:po_clinical_studio/app/app.dart';
import 'package:po_clinical_studio/core/services/connectivity_service.dart';
import 'package:po_clinical_studio/database/database.dart';
import 'package:po_clinical_studio/database/database_provider.dart';
import 'package:po_clinical_studio/sync/sync_queue.dart';

void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.patientsDao.ensureDefaultWorkspace();
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('opens Sync Center and resolves a conflict manually', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1120, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final SyncQueue queue = SyncQueue(db);
    final String opId = await queue.enqueue(
      entityType: 'patients',
      entityId: 'p-1',
      operationType: 'update',
      baseRevision: 1,
      payloadJson: jsonEncode(<String, Object?>{'fullName': 'Local Name'}),
    );
    await queue.markConflict(
      opId: opId,
      remoteRevision: 3,
      remotePayloadJson: jsonEncode(<String, Object?>{
        'fullName': 'Remote Name',
      }),
    );

    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            appDatabaseProvider.overrideWithValue(db),
            connectivityStatusProvider.overrideWith(
              (ref) =>
                  Stream<ConnectivityStatus>.value(ConnectivityStatus.offline),
            ),
          ],
          child: const PoClinicalStudioApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Sync Center'));
      await tester.pumpAndSettle();

      expect(find.text('Conflicts: 1'), findsOneWidget);
      await tester.tap(find.text('Resolve'));
      await tester.pumpAndSettle();

      expect(find.text('Local: Local Name'), findsOneWidget);
      expect(find.text('Remote: Remote Name'), findsOneWidget);

      await tester.tap(find.text('Keep local (new rev)'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Conflicts: 0'), findsOneWidget);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 20));
    }
  });
}
