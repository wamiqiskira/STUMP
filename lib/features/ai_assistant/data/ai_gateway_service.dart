import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../app/environment.dart';
import '../../../core/errors/app_exception.dart';
import '../domain/ai_models.dart';

/// Result of requesting the next conversational question from the AI gateway.
class AiNextTurnResult {
  const AiNextTurnResult({
    required this.question,
    required this.missingTopics,
    required this.contradictions,
    required this.creditsCharged,
    required this.isPendingCloudProcessing,
  });

  final String question;
  final List<String> missingTopics;
  final List<String> contradictions;
  final double creditsCharged;
  final bool isPendingCloudProcessing;
}

/// Result of structured clinical history extraction (always `ai_generated`).
class AiExtractionResult {
  const AiExtractionResult({
    required this.draft,
    required this.creditsCharged,
    required this.providerMode,
    required this.isPendingCloudProcessing,
  });

  final AiExtractionDraft draft;
  final double creditsCharged;
  final String providerMode;
  final bool isPendingCloudProcessing;
}

/// Abstraction over the backend AI gateway. Zero permanent OpenAI keys live in APK.
abstract interface class AiGatewayService {
  Future<AiNextTurnResult> nextTurn({
    required String clinicId,
    required String accessToken,
    required String sessionId,
    required AiLanguage language,
    required String protocolTitle,
    required String transcript,
  });

  Future<AiExtractionResult> extractHistory({
    required String clinicId,
    required String accessToken,
    required String sessionId,
    required AiLanguage language,
    required String protocolTitle,
    required String transcript,
  });
}

/// Safe offline fallback that NEVER fabricates dummy clinical AI answers.
class OfflinePendingAiService implements AiGatewayService {
  const OfflinePendingAiService();

  @override
  Future<AiNextTurnResult> nextTurn({
    required String clinicId,
    required String accessToken,
    required String sessionId,
    required AiLanguage language,
    required String protocolTitle,
    required String transcript,
  }) async {
    return const AiNextTurnResult(
      question:
          'Offline / local-only mode: transcript is saved safely on this device. '
          'Connect to the configured AI gateway to request follow-up questions.',
      missingTopics: <String>[],
      contradictions: <String>[],
      creditsCharged: 0,
      isPendingCloudProcessing: true,
    );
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
    return const AiExtractionResult(
      draft: AiExtractionDraft(
        unansweredQuestions: <String>[
          'Offline / gateway unconfigured: no AI extraction was generated. '
              'Review your saved transcript or complete extraction when online.',
        ],
      ),
      creditsCharged: 0,
      providerMode: 'offline_pending',
      isPendingCloudProcessing: true,
    );
  }
}

/// Dio REST client calling the `ai-gateway` Supabase Edge Function.
class SupabaseAiGatewayService implements AiGatewayService {
  SupabaseAiGatewayService({required EnvironmentConfig environment, Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: environment.supabaseUrl,
              connectTimeout: const Duration(seconds: 25),
              receiveTimeout: const Duration(seconds: 45),
              headers: <String, String>{
                'apikey': environment.supabaseAnonKey,
                'Content-Type': 'application/json',
              },
            ),
          );

  final Dio _dio;

  @override
  Future<AiNextTurnResult> nextTurn({
    required String clinicId,
    required String accessToken,
    required String sessionId,
    required AiLanguage language,
    required String protocolTitle,
    required String transcript,
  }) async {
    try {
      final Response<Map<String, Object?>> res = await _dio
          .post<Map<String, Object?>>(
            '/functions/v1/ai-gateway',
            options: Options(
              headers: <String, String>{'Authorization': 'Bearer $accessToken'},
            ),
            data: <String, Object?>{
              'action': 'next_turn',
              'clinic_id': clinicId,
              'ai_session_id': sessionId,
              'language': language.code,
              'protocol': protocolTitle,
              'transcript': transcript,
            },
          );
      final Map<String, Object?> data = res.data ?? const {};
      final String rawTurn = (data['turn_raw'] as String?) ?? '{}';
      final Map<String, Object?> parsed = _safeDecode(rawTurn);
      final Map<String, Object?> usage =
          (data['usage'] as Map<String, Object?>?) ?? const {};
      return AiNextTurnResult(
        question: (parsed['question'] as String?) ?? '',
        missingTopics: _toStringList(parsed['missing_topics']),
        contradictions: _toStringList(parsed['contradictions']),
        creditsCharged: (usage['credits_charged'] as num?)?.toDouble() ?? 0,
        isPendingCloudProcessing: false,
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 402) {
        throw const ValidationException(
          'Insufficient AI credits in clinic wallet. Add credits or configure BYOK.',
        );
      }
      throw OfflineException(
        'AI gateway unavailable (${e.message}). Transcript remains saved locally.',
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
    try {
      final Response<Map<String, Object?>> res = await _dio
          .post<Map<String, Object?>>(
            '/functions/v1/ai-gateway',
            options: Options(
              headers: <String, String>{'Authorization': 'Bearer $accessToken'},
            ),
            data: <String, Object?>{
              'action': 'extract_history',
              'clinic_id': clinicId,
              'ai_session_id': sessionId,
              'language': language.code,
              'protocol': protocolTitle,
              'transcript': transcript,
            },
          );
      final Map<String, Object?> data = res.data ?? const {};
      final String rawExtraction = (data['extraction_raw'] as String?) ?? '{}';
      final Map<String, Object?> usage =
          (data['usage'] as Map<String, Object?>?) ?? const {};
      return AiExtractionResult(
        draft: AiExtractionDraft.fromRawJson(rawExtraction),
        creditsCharged: (usage['credits_charged'] as num?)?.toDouble() ?? 0,
        providerMode: (data['provider_mode'] as String?) ?? 'shared_pool',
        isPendingCloudProcessing: false,
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 402) {
        throw const ValidationException(
          'Insufficient AI credits in clinic wallet. Add credits or configure BYOK.',
        );
      }
      throw OfflineException(
        'AI extraction unavailable (${e.message}). Session preserved for retry.',
      );
    }
  }

  Map<String, Object?> _safeDecode(String raw) {
    try {
      final Object? d = jsonDecode(raw);
      if (d is Map<String, Object?>) return d;
    } catch (_) {
      // fallback
    }
    return const <String, Object?>{};
  }

  List<String> _toStringList(Object? v) {
    if (v is List<Object?>) {
      return v
          .map((e) => e?.toString().trim() ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
    }
    return const <String>[];
  }
}
