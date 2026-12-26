import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/services/app_foreground_waiter.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/oauth_loopback_server.dart';
import '../data/auth_repository.dart';
import '../domain/auth_models.dart';
import 'auth_providers.dart';

/// Launches Google Sign-In using:
/// 1. Native Android/iOS Credential Manager / account picker (`grant_type=id_token`)
///    when `GOOGLE_WEB_CLIENT_ID` is configured — displays **P&O Clinical Studio**
///    directly without showing `*.supabase.co` in a browser tab.
/// 2. Resilient browser OAuth 2.0 + PKCE (`s256`) over an ephemeral
///    `http://127.0.0.1:<port>/auth/callback` listener as fallback (auto-dismissing
///    Chrome Custom Tabs and waiting for foreground resume before `/token` POST).
Future<({AuthSession? session, String? error})> runGoogleOAuthFlow({
  required BuildContext context,
  required WidgetRef ref,
}) async {
  final env = ref.read(environmentConfigProvider);

  // Fast path: native mobile Google Sign-In branded as "P&O Clinical Studio".
  final bool isMobile =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  if (isMobile && env.hasGoogleWebClientId) {
    String? nativeIdToken;
    String? nativeAccessToken;
    bool userCancelledNative = false;
    try {
      final GoogleSignIn googleSignIn = GoogleSignIn(
        serverClientId: env.googleWebClientId,
        scopes: const <String>['email', 'profile'],
      );
      try {
        await googleSignIn.signOut();
      } catch (_) {
        // Ignore if no previous Google session was cached.
      }
      final GoogleSignInAccount? account = await googleSignIn.signIn();
      if (account == null) {
        // User explicitly cancelled the native account picker.
        userCancelledNative = true;
      } else {
        final GoogleSignInAuthentication googleAuth =
            await account.authentication;
        nativeIdToken = googleAuth.idToken;
        nativeAccessToken = googleAuth.accessToken;
      }
    } catch (_) {
      // Non-cancel native/Play Services configuration issue — fall back cleanly to PKCE browser flow.
    }

    if (userCancelledNative) {
      return (session: null, error: null);
    }

    if (nativeIdToken != null && nativeIdToken.trim().isNotEmpty) {
      try {
        await ref
            .read(authSessionProvider.notifier)
            .signInWithGoogleIdToken(
              idToken: nativeIdToken,
              accessToken: nativeAccessToken,
            );
        return (
          session: ref.read(authSessionProvider).valueOrNull,
          error: null,
        );
      } on AuthException catch (e) {
        return (session: null, error: e.message);
      } catch (e) {
        return (session: null, error: e.toString());
      }
    }
  }

  if (!context.mounted) return (session: null, error: null);
  final AuthRepository authRepo = ref.read(authRepositoryProvider);

  OAuthLoopbackServer? loopbackServer;
  String redirectUri = env.authRedirectUri.trim();
  try {
    if (redirectUri.isEmpty) {
      loopbackServer = await OAuthLoopbackServer.start(
        pageTitle: 'P&O Clinical Studio — Sign in with Google',
        successHeading: 'Signed in with Google',
        successDetail:
            'You can close this tab and return to P&O Clinical Studio.',
      );
      redirectUri = loopbackServer.redirectUri;
    }

    final SupabaseOAuthPending pending = authRepo.beginGoogleOAuth(
      redirectUri: redirectUri,
    );

    bool launched = false;
    try {
      launched = await launchUrl(
        pending.authorizeUri,
        mode: LaunchMode.inAppBrowserView,
      );
    } catch (_) {
      launched = false;
    }
    if (!launched) {
      launched = await launchUrl(
        pending.authorizeUri,
        mode: LaunchMode.externalApplication,
      );
    }
    if (!launched && !context.mounted) {
      return (session: null, error: 'Could not open browser for sign-in.');
    }
    if (!context.mounted) {
      return (session: null, error: null);
    }

    OAuthCallbackResult? callbackResult;
    bool useManualPaste = loopbackServer == null;

    if (loopbackServer != null) {
      final OAuthLoopbackServer server = loopbackServer;
      BuildContext? dialogContext;
      bool dialogOpen = true;
      bool settledByServer = false;

      final Future<OAuthCallbackResult> serverFuture = server
          .waitForCallback()
          .then((OAuthCallbackResult res) {
            settledByServer = true;
            callbackResult = res;
            final BuildContext? dCtx = dialogContext;
            if (dialogOpen && dCtx != null && dCtx.mounted) {
              Navigator.of(dCtx).pop('callback');
            }
            return res;
          })
          .catchError((Object err) {
            settledByServer = true;
            callbackResult = OAuthCallbackResult(
              error: 'timeout',
              errorDescription: 'Sign-in timed out ($err). Please try again.',
            );
            final BuildContext? dCtx = dialogContext;
            if (dialogOpen && dCtx != null && dCtx.mounted) {
              Navigator.of(dCtx).pop('callback');
            }
            return callbackResult!;
          });

      final String? action = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext ctx) {
          dialogContext = ctx;
          return _GoogleWaitingDialog(redirectUri: redirectUri);
        },
      );
      dialogOpen = false;

      if (action == 'manual') {
        useManualPaste = true;
        await server.close();
      } else if (action == 'cancel' || action == null) {
        await server.close();
        return (session: null, error: null);
      } else if (settledByServer) {
        await serverFuture;
      }
    }

    if (useManualPaste) {
      if (!context.mounted) return (session: null, error: null);
      final String? manualInput = await showDialog<String>(
        context: context,
        builder:
            (BuildContext ctx) =>
                _GoogleCallbackDialog(redirectUriHint: '$redirectUri?code=...'),
      );
      if (manualInput == null || manualInput.trim().isEmpty) {
        return (session: null, error: null);
      }
      final parsed = AuthRepository.parseOAuthCallbackInput(manualInput);
      callbackResult = OAuthCallbackResult(
        code: parsed.code,
        error: parsed.error,
        errorDescription: parsed.errorDescription,
      );
    }

    final OAuthCallbackResult? result = callbackResult;
    if (result == null || result.error == 'cancelled') {
      return (session: null, error: null);
    }
    if (result.hasError) {
      return (
        session: null,
        error:
            'Google sign-in error: ${result.errorDescription ?? result.error}',
      );
    }
    if (!result.hasCode) {
      return (
        session: null,
        error: 'Google sign-in returned without an authorization code.',
      );
    }

    // Dismiss Chrome Custom Tabs & wait until Android resumes foreground networking.
    await ensureAppForegroundForOAuth();

    await ref
        .read(authSessionProvider.notifier)
        .completeGoogleOAuth(pending: pending, authCode: result.code!);
    return (session: ref.read(authSessionProvider).valueOrNull, error: null);
  } catch (e) {
    return (session: null, error: e.toString());
  } finally {
    if (loopbackServer != null) {
      await loopbackServer.close();
    }
  }
}

/// Crisp vector Google "G" badge (100% offline, zero external assets).
class GoogleBadgeIcon extends StatelessWidget {
  const GoogleBadgeIcon({super.key, this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleGPainter()),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double stroke = size.width * 0.2;
    final Rect rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: (size.width - stroke) / 2,
    );
    final Paint paint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.butt;

    // Blue top-right arc + crossbar
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.35, 1.35, false, paint);
    canvas.drawLine(
      Offset(size.width * 0.52, size.height / 2),
      Offset(size.width * 0.96, size.height / 2),
      Paint()
        ..color = const Color(0xFF4285F4)
        ..strokeWidth = stroke * 0.92
        ..strokeCap = StrokeCap.butt,
    );

    // Green bottom arc
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 1.0, 1.25, false, paint);

    // Yellow left arc
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.25, 1.15, false, paint);

    // Red top arc
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, 3.4, math.pi * 2 - 3.75, false, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _GoogleWaitingDialog extends StatelessWidget {
  const _GoogleWaitingDialog({required this.redirectUri});

  final String redirectUri;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Waiting for Google sign-in'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Finish selecting your Google account in the browser...',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'After authorizing, Google will redirect back automatically via '
              'the local loopback listener:\n$redirectUri',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop('manual'),
          child: const Text('Paste callback URL instead'),
        ),
        FilledButton.tonal(
          onPressed: () => Navigator.of(context).pop('cancel'),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

class _GoogleCallbackDialog extends StatefulWidget {
  const _GoogleCallbackDialog({required this.redirectUriHint});

  final String redirectUriHint;

  @override
  State<_GoogleCallbackDialog> createState() => _GoogleCallbackDialogState();
}

class _GoogleCallbackDialogState extends State<_GoogleCallbackDialog> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Complete Google sign-in'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'After signing in with Google in the browser, paste the '
              'redirected callback URL below.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ctrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Callback URL',
                hintText: widget.redirectUriHint,
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (_ctrl.text.trim().isEmpty) return;
            Navigator.of(context).pop(_ctrl.text.trim());
          },
          child: const Text('Verify & sign in'),
        ),
      ],
    );
  }
}
