import '../../../core/services/oauth_loopback_server.dart';

/// Parsed query parameters captured from the local loopback OAuth redirect.
class SiwcCallbackResult {
  const SiwcCallbackResult({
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

/// Ephemeral `http://127.0.0.1:<port>/auth/callback` server for open-source
/// Sign in with ChatGPT (SIWC) dynamic registration.
///
/// Delegates to the shared [OAuthLoopbackServer].
class SiwcLoopbackServer {
  SiwcLoopbackServer._(this._inner);

  final OAuthLoopbackServer _inner;

  int get port => _inner.port;

  /// Exact loopback redirect URI sent to both `/authorize` and `/oauth/token`.
  String get redirectUri => _inner.redirectUri;

  bool get isClosed => _inner.isClosed;

  /// Starts listening on `127.0.0.1` with an ephemeral OS-assigned port.
  static Future<SiwcLoopbackServer> start({
    String callbackPath = '/auth/callback',
  }) async {
    final OAuthLoopbackServer inner = await OAuthLoopbackServer.start(
      callbackPath: callbackPath,
      pageTitle: 'P&O Clinical Studio — Sign in with ChatGPT',
      successHeading: 'ChatGPT connected',
      successDetail:
          'Tap the close (X) button at the top-left to return to P&O Clinical Studio and finish connecting.',
      brandLabel: 'P&O Clinical Studio • Local Loopback OAuth',
    );
    return SiwcLoopbackServer._(inner);
  }

  /// Sets the expected OAuth `state` parameter so mismatched requests receive
  /// HTTP 400 without consuming the listener.
  void setExpectedState(String state) => _inner.setExpectedState(state);

  /// Waits for the browser redirect callback or closes on timeout.
  Future<SiwcCallbackResult> waitForCallback({
    Duration timeout = const Duration(minutes: 5),
  }) async {
    final OAuthCallbackResult res = await _inner.waitForCallback(
      timeout: timeout,
    );
    return SiwcCallbackResult(
      code: res.code,
      state: res.state,
      clientId: res.clientId,
      scope: res.scope,
      error: res.error,
      errorDescription: res.errorDescription,
      queryKeys: res.queryKeys,
      receivedAt: res.receivedAt,
    );
  }

  /// Idempotently shuts down the loopback socket.
  Future<void> close() => _inner.close();
}
