import 'dart:async';
import 'dart:io';

/// Parsed query parameters captured from a local loopback OAuth redirect.
class OAuthCallbackResult {
  const OAuthCallbackResult({
    this.code,
    this.state,
    this.clientId,
    this.scope,
    this.error,
    this.errorDescription,
    this.queryKeys = const <String>[],
    this.receivedAt,
  });

  final String? code;
  final String? state;
  final String? clientId;
  final String? scope;
  final String? error;
  final String? errorDescription;
  final List<String> queryKeys;
  final DateTime? receivedAt;

  bool get hasError => error != null && error!.trim().isNotEmpty;
  bool get hasCode => code != null && code!.trim().isNotEmpty;
}

/// Ephemeral `http://127.0.0.1:<port><callbackPath>` HTTP listener for
/// browser-based OAuth 2.0 + PKCE callbacks (Supabase Google Sign-In and
/// OpenAI open-source Sign in with ChatGPT).
///
/// Strictly binds `127.0.0.1` (never `localhost`) on an OS-assigned port `0`,
/// serves a clean confirmation page, ignores unrelated paths such as
/// `/favicon.ico`, and closes immediately once the callback is captured.
class OAuthLoopbackServer {
  OAuthLoopbackServer._({
    required HttpServer server,
    required String callbackPath,
    required String pageTitle,
    required String successHeading,
    required String successDetail,
    required String brandLabel,
  }) : _server = server,
       _callbackPath = callbackPath,
       _pageTitle = pageTitle,
       _successHeading = successHeading,
       _successDetail = successDetail,
       _brandLabel = brandLabel;

  final HttpServer _server;
  final String _callbackPath;
  final String _pageTitle;
  final String _successHeading;
  final String _successDetail;
  final String _brandLabel;
  final Completer<OAuthCallbackResult> _completer =
      Completer<OAuthCallbackResult>();
  StreamSubscription<HttpRequest>? _subscription;
  String? _expectedState;
  bool _closed = false;

  /// Restricts completion of the listener to callbacks carrying this exact
  /// OAuth `state` parameter. Mismatched requests receive HTTP 400 and do NOT
  /// consume the single-use listener.
  void setExpectedState(String state) {
    _expectedState = state;
  }

  int get port => _server.port;

  /// Exact loopback redirect URI sent to authorization and token endpoints.
  String get redirectUri => 'http://127.0.0.1:$port$_callbackPath';

  bool get isClosed => _closed;

  /// Starts listening on `127.0.0.1` with an ephemeral OS-assigned port.
  static Future<OAuthLoopbackServer> start({
    String callbackPath = '/auth/callback',
    String pageTitle = 'P&O Clinical Studio — Sign in',
    String successHeading = 'Sign-in complete',
    String successDetail =
        'Tap the close (X) button at the top-left to return to P&O Clinical Studio and finish connecting.',
    String brandLabel = 'P&O Clinical Studio • Local Loopback OAuth',
  }) async {
    final String normalizedPath =
        callbackPath.startsWith('/') ? callbackPath : '/$callbackPath';
    final HttpServer server = await HttpServer.bind(
      InternetAddress.loopbackIPv4,
      0,
    );
    final OAuthLoopbackServer instance = OAuthLoopbackServer._(
      server: server,
      callbackPath: normalizedPath,
      pageTitle: pageTitle,
      successHeading: successHeading,
      successDetail: successDetail,
      brandLabel: brandLabel,
    );
    instance._listen();
    return instance;
  }

  void _listen() {
    _subscription = _server.listen((HttpRequest request) async {
      if (request.method != 'GET' || request.uri.path != _callbackPath) {
        request.response
          ..statusCode = HttpStatus.notFound
          ..headers.contentType = ContentType.text
          ..write('Not found');
        await request.response.close();
        return;
      }

      final Map<String, String> q = request.uri.queryParameters;
      final String? expectedState = _expectedState;
      if (expectedState != null &&
          expectedState.isNotEmpty &&
          q['state'] != expectedState) {
        request.response
          ..statusCode = HttpStatus.badRequest
          ..headers.set(HttpHeaders.cacheControlHeader, 'no-store')
          ..headers.set('Referrer-Policy', 'no-referrer')
          ..headers.contentType = ContentType.text
          ..write('Invalid sign-in state');
        await request.response.close();
        return;
      }

      final OAuthCallbackResult result = OAuthCallbackResult(
        code: q['code'],
        state: q['state'],
        clientId: q['client_id'],
        scope: q['scope'],
        error: q['error'],
        errorDescription: q['error_description'],
        queryKeys: q.keys.toList(growable: false),
        receivedAt: DateTime.now().toUtc(),
      );

      final bool isError = result.hasError || !result.hasCode;
      request.response
        ..statusCode = HttpStatus.ok
        ..headers.set(HttpHeaders.cacheControlHeader, 'no-store')
        ..headers.set('Referrer-Policy', 'no-referrer')
        ..headers.contentType = ContentType.html
        ..write(_buildHtmlPage(isError: isError, result: result));
      await request.response.close();

      if (!_completer.isCompleted) {
        _completer.complete(result);
      }
      unawaited(close());
    });
  }

  /// Waits for the browser redirect callback or closes on timeout.
  Future<OAuthCallbackResult> waitForCallback({
    Duration timeout = const Duration(minutes: 5),
  }) async {
    try {
      return await _completer.future.timeout(timeout);
    } on TimeoutException {
      await close();
      rethrow;
    }
  }

  /// Idempotently shuts down the loopback socket.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _subscription?.cancel();
    _subscription = null;
    await _server.close(force: true);
    if (!_completer.isCompleted) {
      _completer.complete(
        const OAuthCallbackResult(
          error: 'cancelled',
          errorDescription: 'Sign-in cancelled.',
        ),
      );
    }
  }

  String _buildHtmlPage({
    required bool isError,
    required OAuthCallbackResult result,
  }) {
    final String heading =
        isError ? 'Sign-in was not completed' : _successHeading;
    final String detail =
        isError
            ? _escapeHtml(
              result.errorDescription ??
                  result.error ??
                  'No authorization code was returned.',
            )
            : _escapeHtml(_successDetail);
    final String accent = isError ? '#9B2C2C' : '#205641';
    final String badgeBg = isError ? '#FCEAEA' : '#E3EFE9';
    final String badgeText =
        isError ? 'Action required' : 'Authorization ready';

    return '''
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>${_escapeHtml(_pageTitle)}</title>
  <style>
    body {
      margin: 0;
      min-height: 100vh;
      display: flex;
      align-items: center;
      justify-content: center;
      background: #F8F9F3;
      color: #172821;
      font-family: system-ui, -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif;
      padding: 24px;
      box-sizing: border-box;
    }
    .card {
      max-width: 420px;
      width: 100%;
      background: #FFFFFF;
      border: 1px solid #DDD8CC;
      border-radius: 16px;
      padding: 28px 24px;
      box-shadow: 0 8px 24px rgba(23, 40, 33, 0.06);
      text-align: center;
    }
    .badge {
      display: inline-block;
      padding: 6px 12px;
      border-radius: 999px;
      font-size: 12px;
      font-weight: 600;
      background: $badgeBg;
      color: $accent;
      margin-bottom: 14px;
    }
    h1 {
      margin: 0 0 10px;
      font-size: 22px;
      line-height: 1.25;
      color: #172821;
    }
    p {
      margin: 0;
      font-size: 15px;
      line-height: 1.5;
      color: #42564E;
    }
    .brand {
      margin-top: 20px;
      font-size: 12px;
      color: #6B7B74;
    }
  </style>
</head>
<body>
  <div class="card">
    <div class="badge">$badgeText</div>
    <h1>$heading</h1>
    <p>$detail</p>
    <div class="brand">${_escapeHtml(_brandLabel)}</div>
  </div>
  <script>try{history.replaceState(null, "", "/auth/complete");}catch(_){}</script>
</body>
</html>
''';
  }

  String _escapeHtml(String value) {
    return value
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#39;');
  }
}
