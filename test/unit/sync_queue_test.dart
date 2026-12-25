import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/database/database.dart';
import 'package:po_clinical_studio/sync/sync_queue.dart';

void main() {
  late AppDatabase db;
  late SyncQueue queue;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    queue = SyncQueue(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('enqueues idempotent operations and streams pending count', () async {
    expect(await queue.watchPendingCount().first, 0);

    final String opId = await queue.enqueue(
      entityType: 'patients',
      entityId: 'pat-100',
      operationType: 'insert',
      payloadJson: '{"patient_number":"PO-2026-000100"}',
      idempotencyKey: 'patients:pat-100:v1',
    );
    expect(opId, isNotEmpty);
    expect(await queue.watchPendingCount().first, 1);

    final pending = await queue.getPendingOperations();
    expect(pending.length, 1);
    expect(pending.single.idempotencyKey, 'patients:pat-100:v1');
    expect(pending.single.syncState, 'pending');
  });
}
