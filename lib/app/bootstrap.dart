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
  // Eagerly open the offline SQLite database so schema initialization happens
  // deterministically during startup.
  await container.read(appDatabaseProvider).dashboardDao.countTables();

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const PoClinicalStudioApp(),
    ),
  );
}
