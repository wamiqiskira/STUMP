import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/errors/app_exception.dart';
import '../domain/ai_models.dart';
import 'ai_gateway_service.dart';
import 'siwc_auth_service.dart';

/// Bring Your Own ChatGPT (SIWC) inference client calling OpenAI Responses API.
///
/// Uses the clinician's own OAuth PKCE token (`chatgpt.tokens.use.direct`) —
/// NO platform-hosted/native OpenAI API key is ever required or embedded.
class SiwcChatGptAiGatewayService implements AiGatewayService {
  SiwcChatGptAiGatewayService({
    required SiwcAuthService authService,
    this.model = 'gpt-4o-mini',
    Dio? dio,
  }) : _authService = authService,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: 'https://api.openai.com',
               connectTimeout: const Duration(seconds: 25),
               receiveTimeout: const Duration(seconds: 60),
               headers: const <String, String>{
                 'Content-Type': 'application/json',
               },
             ),
           );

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

  Future<String?> _resolveTokenWithSharingScope() async {
    final SiwcSession? session = await _authService.restoreSession();
    if (session == null || !session.hasTokenSharingScope) return null;
    return _authService.getValidAccessToken();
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
      final Response<Map<String, Object?>>
      res = await _dio.post<Map<String, Object?>>(
        '/v1/responses',
        options: Options(
          headers: <String, String>{'Authorization': 'Bearer $siwcToken'},
        ),
        data: <String, Object?>{
          'model': model,
          'instructions': _clinicalSafetyInstructions,
          'input': jsonEncode(<String, Object?>{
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
          'text': <String, Object?>{
            'format': <String, String>{'type': 'json_object'},
          },
        },
      );
      final String rawText = _extractResponsesText(res.data ?? const {});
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
      final Response<Map<String, Object?>>
      res = await _dio.post<Map<String, Object?>>(
        '/v1/responses',
        options: Options(
          headers: <String, String>{'Authorization': 'Bearer $siwcToken'},
        ),
        data: <String, Object?>{
          'model': model,
          'instructions': _clinicalSafetyInstructions,
          'input': jsonEncode(<String, Object?>{
            'task':
                'Extract structured P&O clinical history strictly from the transcript.',
            'language': language.code,
            'protocol_context': protocolTitle,
            'required_keys': _requiredKeys,
            'also_include': <String>['unanswered_questions', 'contradictions'],
            'transcript': transcript,
          }),
          'text': <String, Object?>{
            'format': <String, String>{'type': 'json_object'},
          },
        },
      );
      final String rawText = _extractResponsesText(res.data ?? const {});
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

  String _extractResponsesText(Map<String, Object?> body) {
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

  Map<String, Object?> _safeDecode(String raw) {
    try {
      final Object? d = jsonDecode(raw);
      if (d is Map<String, Object?>) return d;
    } catch (_) {
      // ignore malformed JSON
    }
    return const <String, Object?>{};
  }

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
