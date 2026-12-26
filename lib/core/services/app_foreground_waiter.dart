import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Dismisses Chrome Custom Tabs / in-app browser and waits until the app is
/// back in the foreground (`AppLifecycleState.resumed`) before making an OAuth
/// token exchange POST.
///
/// On Android 12+ / OxygenOS / ColorOS, firing a network POST while the app is
/// still backgrounded behind Chrome Custom Tabs can fail with
/// `SocketException: Failed host lookup` due to background UID networking rules.
Future<void> ensureAppForegroundForOAuth({
  Duration timeout = const Duration(seconds: 25),
  Duration settleDelay = const Duration(milliseconds: 350),
}) async {
  try {
    unawaited(
      closeInAppWebView().catchError((Object _) {
        // Ignore on platforms/tests where no in-app webview is active.
      }),
    );
  } catch (_) {
    // Safe fallback if plugin channel is unavailable (e.g. unit/widget tests).
  }

  final WidgetsBinding binding = WidgetsBinding.instance;
  if (binding.lifecycleState != AppLifecycleState.resumed) {
    final Completer<void> resumed = Completer<void>();
    final AppLifecycleListener listener = AppLifecycleListener(
      onResume: () {
        if (!resumed.isCompleted) resumed.complete();
      },
    );
    try {
      await resumed.future.timeout(timeout);
    } on TimeoutException {
      // Proceed and rely on connection retry / DoH fallback.
    } finally {
      listener.dispose();
    }
  }

  if (settleDelay > Duration.zero) {
    await Future<void>.delayed(settleDelay);
  }
}
