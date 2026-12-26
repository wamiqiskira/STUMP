import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/services/resilient_http_client.dart';
import '../domain/ai_models.dart';
import 'ai_gateway_service.dart';
import 'siwc_auth_service.dart';

/// Bring Your Own ChatGPT (SIWC) inference client calling OpenAI Responses API.
///
/// Uses the clinician's own OAuth PKCE token (`chatgpt.tokens.use.direct`) —
/// NO platform-hosted/native OpenAI API key is ever required or embedded.
/// Per OpenAI's SIWC Responses API specification, HTTP inference requests set
/// `store: false` and `stream: true`.
class SiwcChatGptAiGatewayService implements AiGatewayService {
  SiwcChatGptAiGatewayService({
    required SiwcAuthService authService,
    this.model = '',
    Dio? dio,
  }) : _authService = authService,
       _dio =
           dio ??
           ResilientHttpClient.createDio(
             baseUrl: 'https://api.openai.com',
             connectTimeout: const Duration(seconds: 25),
             receiveTimeout: const Duration(seconds: 60),
             headers: const <String, Object?>{
               'Content-Type': 'application/json',
             },
           );

  static const String _fallbackModelSlug = 'gpt-4o-mini';

  static const String _clinicalSafetyInstructions = '''
You are a structured clinical history-taking assistant for Prosthetics and Orthotics (P&O).
STRICT CLINICAL SAFETY RULES:
1. NEVER invent symptoms, dates, medical histories, diagnoses, medications, or measurements.
2. NEVER prescribe a device independently.
3. Explicitly list unanswered questions in "unanswered_questions".
4. Explicitly flag conflicting statements in "contradictions".
5. Distinguish patient-reported statements from clinician observations.
6. Leave missing fields explicitly empty ("").
7. Return valid JSON ONLY. Output is labelled "ai_generated" and requires clinician approval.
''';

  static const List<String> _requiredKeys = <String>[
    'chief_complaint',
    'history_of_present_illness',
    'past_medical_history',
    'surgical_history',
    'medication_history',
    'po_history',
    'functional_history',
    'relevant_examination_history',
    'patient_goals',
    'additional_clinician_notes',
  ];

  final SiwcAuthService _authService;
  final String model;
  final Dio _dio;
  String? _cachedDiscoveredModel;

  Future<String?> _resolveTokenWithSharingScope() async {
    final SiwcSession? session = await _authService.restoreSession();
    if (session == null || !session.hasTokenSharingScope) return null;
    return _authService.getValidAccessToken();
  }

  /// Resolves the model slug from an explicit override or `GET /v1/models`.
  Future<String> resolveModel(String accessToken) async {
    final String explicit = model.trim();
    if (explicit.isNotEmpty) return explicit;
    if (_cachedDiscoveredModel != null && _cachedDiscoveredModel!.isNotEmpty) {
      return _cachedDiscoveredModel!;
    }
    try {
      final Response<Object?> res =
          await ResilientHttpClient.runWithConnectionRetry(
            () => _dio.get<Object?>(
              '/v1/models',
              options: Options(
                headers: <String, String>{
                  'Authorization': 'Bearer $accessToken',
                  'Accept': 'application/json',
                },
              ),
            ),
          );
      final Object? raw = res.data;
      final Map<String, Object?>? body =
          raw is Map<String, Object?>
              ? raw
              : (raw is String ? _safeDecode(raw) : null);
      final Object? listRaw = body?['models'] ?? body?['data'];
      if (listRaw is List<Object?>) {
        String? firstAny;
        for (final Object? entry in listRaw) {
          if (entry is! Map<String, Object?>) continue;
          final String slug =
              (entry['slug'] as String?)?.trim() ??
              (entry['id'] as String?)?.trim() ??
              '';
          if (slug.isEmpty) continue;
          firstAny ??= slug;
          final String visibility = (entry['visibility'] as String?) ?? '';
          if (visibility == 'list') {
            _cachedDiscoveredModel = slug;
            return slug;
          }
        }
        if (firstAny != null) {
          _cachedDiscoveredModel = firstAny;
          return firstAny;
        }
      }
    } catch (_) {
      // Fall through cleanly if /v1/models is unavailable.
    }
    return _fallbackModelSlug;
  }

  @override
  Future<AiNextTurnResult> nextTurn({
    required String clinicId,
    required String accessToken,
    required String sessionId,
    required AiLanguage language,
    required String protocolTitle,
    required String transcript,
  }) async {
    final String? siwcToken = await _resolveTokenWithSharingScope();
    if (siwcToken == null) {
      return const OfflinePendingAiService().nextTurn(
        clinicId: clinicId,
        accessToken: accessToken,
        sessionId: sessionId,
        language: language,
        protocolTitle: protocolTitle,
        transcript: transcript,
      );
    }

    try {
      final String selectedModel = await resolveModel(siwcToken);
      final Response<String>
      res = await ResilientHttpClient.runWithConnectionRetry(
        () => _dio.post<String>(
          '/v1/responses',
          options: Options(
            responseType: ResponseType.plain,
            headers: <String, String>{
              'Authorization': 'Bearer $siwcToken',
              'Accept': 'text/event-stream, application/json',
            },
          ),
          data: <String, Object?>{
            'model': selectedModel,
            'store': false,
            'stream': true,
            'instructions': _clinicalSafetyInstructions,
            'input': <Map<String, String>>[
              <String, String>{
                'role': 'user',
                'content': jsonEncode(<String, Object?>{
                  'task':
                      'Ask ONE concise follow-up question in the requested language without repeating answered topics.',
                  'language': language.code,
                  'protocol_context': protocolTitle,
                  'transcript': transcript,
                  'output_schema': <String, Object?>{
                    'question': 'string',
                    'missing_topics': <String>['string'],
                    'contradictions': <String>['string'],
                  },
                }),
              },
            ],
          },
        ),
      );
      final String rawText = parseResponsesPayload(res.data ?? '');
      final Map<String, Object?> parsed = _safeDecode(rawText);
      return AiNextTurnResult(
        question: (parsed['question'] as String?) ?? '',
        missingTopics: _toStringList(parsed['missing_topics']),
        contradictions: _toStringList(parsed['contradictions']),
        creditsCharged: 0, // Uses clinician's own ChatGPT plan allowance.
        isPendingCloudProcessing: false,
      );
    } on DioException catch (e) {
      throw OfflineException(
        'ChatGPT SIWC request failed (${e.message}). Transcript remains saved locally.',
      );
    }
  }

  @override
  Future<AiExtractionResult> extractHistory({
    required String clinicId,
    required String accessToken,
    required String sessionId,
    required AiLanguage language,
    required String protocolTitle,
    required String transcript,
  }) async {
    final String? siwcToken = await _resolveTokenWithSharingScope();
    if (siwcToken == null) {
      return const OfflinePendingAiService().extractHistory(
        clinicId: clinicId,
        accessToken: accessToken,
        sessionId: sessionId,
        language: language,
        protocolTitle: protocolTitle,
        transcript: transcript,
      );
    }

    try {
      final String selectedModel = await resolveModel(siwcToken);
      final Response<String>
      res = await ResilientHttpClient.runWithConnectionRetry(
        () => _dio.post<String>(
          '/v1/responses',
          options: Options(
            responseType: ResponseType.plain,
            headers: <String, String>{
              'Authorization': 'Bearer $siwcToken',
              'Accept': 'text/event-stream, application/json',
            },
          ),
          data: <String, Object?>{
            'model': selectedModel,
            'store': false,
            'stream': true,
            'instructions': _clinicalSafetyInstructions,
            'input': <Map<String, String>>[
              <String, String>{
                'role': 'user',
                'content': jsonEncode(<String, Object?>{
                  'task':
                      'Extract structured P&O clinical history strictly from the transcript.',
                  'language': language.code,
                  'protocol_context': protocolTitle,
                  'required_keys': _requiredKeys,
                  'also_include': <String>[
                    'unanswered_questions',
                    'contradictions',
                  ],
                  'transcript': transcript,
                }),
              },
            ],
          },
        ),
      );
      final String rawText = stripMarkdownCodeFence(
        parseResponsesPayload(res.data ?? ''),
      );
      return AiExtractionResult(
        draft: AiExtractionDraft.fromRawJson(rawText),
        creditsCharged: 0, // Billed to clinician's own ChatGPT plan via SIWC.
        providerMode: 'chatgpt_siwc',
        isPendingCloudProcessing: false,
      );
    } on DioException catch (e) {
      throw OfflineException(
        'ChatGPT SIWC extraction unavailable (${e.message}). Session preserved locally.',
      );
    }
  }

  /// Parses an OpenAI Responses API SSE stream (`data:` lines) or plain JSON
  /// fallback payload into the extracted assistant output text.
  static String parseResponsesPayload(String rawBody) {
    final String trimmed = rawBody.trim();
    if (trimmed.isEmpty) {
      throw const OfflineException('Empty response from ChatGPT SIWC.');
    }

    final bool looksLikeSse =
        trimmed.startsWith('event:') ||
        trimmed.startsWith('data:') ||
        trimmed.contains('\ndata:');

    if (!looksLikeSse) {
      return _extractResponsesText(_safeDecodeStatic(trimmed));
    }

    final StringBuffer buffer = StringBuffer();
    bool completed = false;
    String completedFallbackText = '';

    for (final String rawLine in const LineSplitter().convert(trimmed)) {
      final String line = rawLine.trim();
      if (!line.startsWith('data:')) continue;
      final String payload = line.substring(5).trim();
      if (payload.isEmpty || payload == '[DONE]') continue;

      final Map<String, Object?> event = _safeDecodeStatic(payload);
      final String type = (event['type'] as String?) ?? '';

      if (type == 'response.output_text.delta') {
        final Object? delta = event['delta'];
        if (delta is String) {
          buffer.write(delta);
        }
      } else if (type == 'response.failed') {
        final Object? resp = event['response'];
        String code = 'unknown_error';
        if (resp is Map<String, Object?>) {
          final Object? err = resp['error'];
          if (err is Map<String, Object?>) {
            code =
                (err['code'] as String?) ?? (err['message'] as String?) ?? code;
          }
        }
        throw OfflineException('Response failed: $code');
      } else if (type == 'response.completed') {
        completed = true;
        final Object? resp = event['response'];
        if (resp is Map<String, Object?>) {
          final String extracted = _extractResponsesText(resp);
          if (extracted != '{}') {
            completedFallbackText = extracted;
          }
        }
      }
    }

    if (buffer.isNotEmpty) {
      if (!completed) {
        throw const OfflineException(
          'Stream ended without response.completed.',
        );
      }
      return buffer.toString();
    }
    if (completedFallbackText.isNotEmpty) {
      return completedFallbackText;
    }
    if (!completed) {
      throw const OfflineException('Stream ended without response.completed.');
    }
    return '{}';
  }

  static String _extractResponsesText(Map<String, Object?> body) {
    final Object? direct = body['output_text'];
    if (direct is String && direct.trim().isNotEmpty) return direct;
    final Object? output = body['output'];
    if (output is List<Object?>) {
      for (final Object? item in output) {
        if (item is Map<String, Object?>) {
          final Object? content = item['content'];
          if (content is List<Object?>) {
            for (final Object? part in content) {
              if (part is Map<String, Object?> && part['text'] is String) {
                return part['text']! as String;
              }
            }
          }
        }
      }
    }
    return '{}';
  }

  /// Strips optional markdown ```json ... ``` fences returned by models when
  /// JSON output format hints are omitted.
  static String stripMarkdownCodeFence(String raw) {
    String text = raw.trim();
    if (!text.startsWith('```')) return text;
    final int firstNewline = text.indexOf('\n');
    if (firstNewline == -1) return text;
    text = text.substring(firstNewline + 1);
    final int closingFence = text.lastIndexOf('```');
    if (closingFence != -1) {
      text = text.substring(0, closingFence);
    }
    return text.trim();
  }

  static Map<String, Object?> _safeDecodeStatic(String raw) {
    try {
      final Object? d = jsonDecode(stripMarkdownCodeFence(raw));
      if (d is Map<String, Object?>) return d;
    } catch (_) {
      // ignore malformed JSON
    }
    return const <String, Object?>{};
  }

  Map<String, Object?> _safeDecode(String raw) => _safeDecodeStatic(raw);

  List<String> _toStringList(Object? v) {
    if (v is List<Object?>) {
      return v
          .map((Object? e) => e?.toString().trim() ?? '')
          .where((String s) => s.isNotEmpty)
          .toList();
    }
    return const <String>[];
  }
}
