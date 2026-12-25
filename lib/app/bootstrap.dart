import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../database/database_provider.dart';
import 'app.dart';

/// Initializes platform bindings, local SQLite database, and global error hooks.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    if (kDebugMode) {
      debugPrint('FlutterError: ${details.exceptionAsString()}');
    }
  };

  final ProviderContainer container = ProviderContainer();
  // Eagerly open the offline SQLite database and seed the local workspace
  // so foreign-key constraints hold immediately before Phase 8 authentication.
  final db = container.read(appDatabaseProvider);
  await db.dashboardDao.countTables();
  await db.patientsDao.ensureDefaultWorkspace();
  await db.casesDao.ensureDeviceCatalogSeeded();
  await db.measurementsDao.ensureStarterTemplatesSeeded();

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const PoClinicalStudioApp(),
    ),
  );
}
