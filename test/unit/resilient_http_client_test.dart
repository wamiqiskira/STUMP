import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/core/services/resilient_http_client.dart';

void main() {
  test('DohResolver parses valid A record and ignores CNAME records', () {
    final String json = jsonEncode(<String, Object?>{
      'Status': 0,
      'Answer': <Object?>[
        <String, Object?>{
          'name': 'example.supabase.co',
          'type': 5,
          'TTL': 300,
          'data': 'proxy.supabase.co.',
        },
        <String, Object?>{
          'name': 'proxy.supabase.co',
          'type': 1,
          'TTL': 180,
          'data': '104.18.38.10',
        },
        <String, Object?>{
          'name': 'proxy.supabase.co',
          'type': 1,
          'TTL': 420,
          'data': '172.64.149.246',
        },
      ],
    });
    final parsed = DohResolver.parseDohJson(json);
    expect(parsed.ips, <String>['104.18.38.10', '172.64.149.246']);
    expect(parsed.ttlSeconds, 180);
  });

  test('DohResolver handles NXDOMAIN, malformed JSON, and TTL clamping', () {
    final nx = DohResolver.parseDohJson('{"Status":3,"Answer":[]}');
    expect(nx.ips, isEmpty);
    expect(nx.ttlSeconds, 0);

    final bad = DohResolver.parseDohJson('not-json');
    expect(bad.ips, isEmpty);
    expect(bad.ttlSeconds, 0);

    final shortTtl = DohResolver.parseDohJson(
      '{"Status":0,"Answer":[{"type":1,"TTL":5,"data":"1.2.3.4"}]}',
    );
    expect(shortTtl.ips, <String>['1.2.3.4']);
    expect(shortTtl.ttlSeconds, 60);
  });

  test(
    'runWithConnectionRetry retries transient connection errors and fails fast on 401',
    () async {
      int attempts = 0;
      final String ok = await ResilientHttpClient.runWithConnectionRetry(
        () async {
          attempts++;
          if (attempts < 3) {
            throw DioException(
              requestOptions: RequestOptions(path: '/auth/v1/token'),
              type: DioExceptionType.connectionError,
              message: 'Failed host lookup',
            );
          }
          return 'recovered';
        },
        backoff: const <Duration>[
          Duration(milliseconds: 5),
          Duration(milliseconds: 5),
        ],
      );
      expect(ok, 'recovered');
      expect(attempts, 3);

      int authAttempts = 0;
      await expectLater(
        () => ResilientHttpClient.runWithConnectionRetry(() async {
          authAttempts++;
          throw DioException(
            requestOptions: RequestOptions(path: '/auth/v1/token'),
            type: DioExceptionType.badResponse,
            response: Response<String>(
              requestOptions: RequestOptions(path: '/auth/v1/token'),
              statusCode: 401,
            ),
          );
        }, backoff: const <Duration>[Duration(milliseconds: 5)]),
        throwsA(isA<DioException>()),
      );
      expect(authAttempts, 1);
    },
  );
}
