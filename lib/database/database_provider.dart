import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database.dart';

/// Singleton Drift database provider, overridable with in-memory DB in tests.
final Provider<AppDatabase> appDatabaseProvider = Provider<AppDatabase>((
  Ref ref,
) {
  final AppDatabase db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
