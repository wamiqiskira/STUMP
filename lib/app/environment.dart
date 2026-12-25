import 'package:material_ui/material_ui.dart';

/// Runtime environment selected via `--dart-define=APP_ENV=dev|staging|prod`.
enum AppEnvironment {
  dev('dev', 'Development'),
  staging('staging', 'Staging'),
  prod('prod', 'Production');

  const AppEnvironment(this.key, this.label);
  final String key;
  final String label;

  static AppEnvironment parse(String raw) {
    final String normalized = raw.trim().toLowerCase();
    return AppEnvironment.values.firstWhere(
      (e) => e.key == normalized,
      orElse: () => AppEnvironment.dev,
    );
  }
}

/// Non-secret runtime configuration supplied at build time via `--dart-define`.
///
/// Permanent AI provider secrets (e.g. OpenAI API keys) must NEVER be added here.
@immutable
class EnvironmentConfig {
  const EnvironmentConfig({
    required this.environment,
    required this.supabaseUrl,
    required this.supabaseAnonKey,
  });

  factory EnvironmentConfig.fromDartDefines() {
    const String env = String.fromEnvironment('APP_ENV', defaultValue: 'dev');
    const String url = String.fromEnvironment('SUPABASE_URL', defaultValue: '');
    const String anonKey = String.fromEnvironment(
      'SUPABASE_ANON_KEY',
      defaultValue: '',
    );
    return EnvironmentConfig(
      environment: AppEnvironment.parse(env),
      supabaseUrl: url.trim(),
      supabaseAnonKey: anonKey.trim(),
    );
  }

  final AppEnvironment environment;
  final String supabaseUrl;
  final String supabaseAnonKey;

  /// True only when a cloud backend URL and public anon key are provided.
  bool get hasCloudBackend =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
