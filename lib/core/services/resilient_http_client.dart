import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

/// RFC 8484 DNS-over-HTTPS fallback resolver queried strictly over IP literals
/// (`1.1.1.1`, fallback `8.8.8.8`) when Android system DNS fails or is
/// ISP-filtered (e.g. `Failed host lookup` on `*.supabase.co` networks).
///
/// TLS certificate verification remains 100% strict — both providers serve
/// trusted IP SAN certificates, and subsequent HTTPS connections pass the
/// **original hostname** to `SecureSocket.secure(host: uri.host)`.
class DohResolver {
  DohResolver._();

  static final Map<String, ({List<String> ips, DateTime expiresAt})> _cache =
      <String, ({List<String> ips, DateTime expiresAt})>{};

  static const Duration _lookupTimeout = Duration(seconds: 4);

  /// Parses an RFC 8484 DNS-JSON payload into IPv4 addresses and clamped TTL.
  static ({List<String> ips, int ttlSeconds}) parseDohJson(String body) {
    try {
      final Object? decoded = jsonDecode(body);
      if (decoded is! Map<String, Object?>) {
        return (ips: const <String>[], ttlSeconds: 0);
      }
      final int status = (decoded['Status'] as num?)?.toInt() ?? -1;
      if (status != 0) {
        return (ips: const <String>[], ttlSeconds: 0);
      }
      final Object? answersRaw = decoded['Answer'];
      if (answersRaw is! List<Object?>) {
        return (ips: const <String>[], ttlSeconds: 0);
      }

      final List<String> ips = <String>[];
      int minTtl = 600;
      for (final Object? entry in answersRaw) {
        if (entry is! Map<String, Object?>) continue;
        final int type = (entry['type'] as num?)?.toInt() ?? 0;
        if (type != 1) continue; // IPv4 A record only (skip CNAME=5, etc.)
        final String data = ((entry['data'] as String?) ?? '').trim();
        final InternetAddress? parsed = InternetAddress.tryParse(data);
        if (parsed != null && parsed.type == InternetAddressType.IPv4) {
          ips.add(parsed.address);
          final int rawTtl = (entry['TTL'] as num?)?.toInt() ?? 300;
          if (rawTtl < minTtl) minTtl = rawTtl;
        }
      }

      final int clampedTtl = ips.isEmpty ? 0 : minTtl.clamp(60, 600);
      return (ips: ips, ttlSeconds: clampedTtl);
    } catch (_) {
      return (ips: const <String>[], ttlSeconds: 0);
    }
  }

  /// Resolves [host] using cached/fresh DoH queries against `1.1.1.1` and `8.8.8.8`.
  static Future<List<InternetAddress>> resolve(String host) async {
    final String normalized = host.trim().toLowerCase();
    final DateTime now = DateTime.now().toUtc();
    final cached = _cache[normalized];
    if (cached != null && now.isBefore(cached.expiresAt)) {
      return cached.ips.map(InternetAddress.new).toList();
    }

    final List<Uri> endpoints = <Uri>[
      Uri.https('1.1.1.1', '/dns-query', <String, String>{
        'name': normalized,
        'type': 'A',
      }),
      Uri.https('8.8.8.8', '/resolve', <String, String>{
        'name': normalized,
        'type': 'A',
      }),
    ];

    for (final Uri endpoint in endpoints) {
      final HttpClient client =
          HttpClient()..connectionTimeout = _lookupTimeout;
      try {
        final HttpClientRequest req = await client
            .getUrl(endpoint)
            .timeout(_lookupTimeout);
        req.headers.set(HttpHeaders.acceptHeader, 'application/dns-json');
        final HttpClientResponse res = await req.close().timeout(
          _lookupTimeout,
        );
        if (res.statusCode != HttpStatus.ok) {
          await res.drain<void>();
          continue;
        }
        final String body = await utf8
            .decodeStream(res)
            .timeout(_lookupTimeout);
        final ({List<String> ips, int ttlSeconds}) parsed = parseDohJson(body);
        if (parsed.ips.isNotEmpty) {
          _cache[normalized] = (
            ips: parsed.ips,
            expiresAt: now.add(Duration(seconds: parsed.ttlSeconds)),
          );
          return parsed.ips.map(InternetAddress.new).toList();
        }
      } catch (_) {
        // Try next DoH resolver.
      } finally {
        client.close(force: true);
      }
    }
    return const <InternetAddress>[];
  }

  /// Clears in-memory DoH cache (useful in tests or network switches).
  static void clearCache() => _cache.clear();
}

/// Factory for resilient [Dio] clients with DNS-over-HTTPS fallback and strict
/// TLS verification, plus transient connection-error retry logic.
class ResilientHttpClient {
  ResilientHttpClient._();

  /// Creates a [Dio] instance backed by an [IOHttpClientAdapter] that falls
  /// back to [DohResolver] if Android system DNS lookup fails.
  static Dio createDio({
    String? baseUrl,
    Map<String, Object?>? headers,
    Duration connectTimeout = const Duration(seconds: 20),
    Duration receiveTimeout = const Duration(seconds: 25),
  }) {
    final Dio dio = Dio(
      BaseOptions(
        baseUrl: baseUrl ?? '',
        connectTimeout: connectTimeout,
        receiveTimeout: receiveTimeout,
        headers: headers,
      ),
    );
    dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () {
        final HttpClient client =
            HttpClient()..connectionTimeout = connectTimeout;
        client.connectionFactory = _connectionFactory;
        return client;
      },
    );
    return dio;
  }

  static Future<ConnectionTask<Socket>> _connectionFactory(
    Uri uri,
    String? proxyHost,
    int? proxyPort,
  ) async {
    final bool isSecure = uri.scheme.toLowerCase() == 'https';
    final int targetPort = uri.hasPort ? uri.port : (isSecure ? 443 : 80);

    if (proxyHost != null && proxyHost.isNotEmpty) {
      return Socket.startConnect(proxyHost, proxyPort ?? 80);
    }

    final InternetAddress? literal = InternetAddress.tryParse(uri.host);
    final Object connectTarget;
    if (literal != null) {
      connectTarget = literal;
    } else {
      InternetAddress? resolved;
      try {
        final List<InternetAddress> sys = await InternetAddress.lookup(
          uri.host,
        ).timeout(const Duration(seconds: 4));
        if (sys.isNotEmpty) {
          resolved = sys.firstWhere(
            (InternetAddress a) => a.type == InternetAddressType.IPv4,
            orElse: () => sys.first,
          );
        }
      } catch (_) {
        // System DNS failed or timed out — fall through to DoH.
      }
      if (resolved == null) {
        final List<InternetAddress> doh = await DohResolver.resolve(uri.host);
        if (doh.isNotEmpty) {
          resolved = doh.first;
        }
      }
      connectTarget = resolved ?? uri.host;
    }

    final ConnectionTask<Socket> tcpTask = await Socket.startConnect(
      connectTarget,
      targetPort,
    );
    if (!isSecure) return tcpTask;

    bool cancelled = false;
    final Future<Socket> secureFuture = tcpTask.socket.then((
      Socket rawSocket,
    ) async {
      if (cancelled) {
        rawSocket.destroy();
        throw const SocketException('Connection cancelled');
      }
      try {
        // Original hostname is passed for strict TLS SNI + certificate verification.
        return await SecureSocket.secure(rawSocket, host: uri.host);
      } catch (_) {
        rawSocket.destroy();
        rethrow;
      }
    });

    return ConnectionTask.fromSocket<Socket>(secureFuture, () {
      cancelled = true;
      tcpTask.cancel();
    });
  }

  /// Retries transient DNS/socket connection errors (never 4xx/5xx HTTP errors).
  static Future<T> runWithConnectionRetry<T>(
    Future<T> Function() action, {
    int maxAttempts = 4,
    List<Duration> backoff = const <Duration>[
      Duration(milliseconds: 400),
      Duration(milliseconds: 900),
      Duration(milliseconds: 1800),
    ],
  }) async {
    Object? lastError;
    StackTrace? lastStack;
    for (int attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        return await action();
      } catch (e, st) {
        lastError = e;
        lastStack = st;
        if (!_isTransientConnectionError(e) || attempt >= maxAttempts - 1) {
          rethrow;
        }
        final Duration delay =
            attempt < backoff.length ? backoff[attempt] : backoff.last;
        await Future<void>.delayed(delay);
      }
    }
    Error.throwWithStackTrace(lastError!, lastStack!);
  }

  static bool _isTransientConnectionError(Object error) {
    if (error is SocketException) return true;
    if (error is DioException) {
      return error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout ||
          error.error is SocketException;
    }
    return false;
  }
}
