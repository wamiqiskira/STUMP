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
/// Permanent AI provider secrets (e.g. OpenAI API keys or client secrets) must
/// NEVER be added here. AI clinical history uses OpenAI's open-source
/// Sign in with ChatGPT (SIWC) dynamic registration flow
/// (`client_id=dynamic_agent_client` + persistent `ext_agent_host_id` over an
/// ephemeral `http://127.0.0.1:<port>/auth/callback` loopback listener) — zero
/// OpenAI form submission, custom domain, or pre-registered client ID required.
@immutable
class EnvironmentConfig {
  const EnvironmentConfig({
    required this.environment,
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    this.authRedirectUri = defaultAuthRedirectUri,
    this.googleWebClientId = '',
    this.siwcClientId = '',
    this.siwcRedirectUri = defaultSiwcRedirectUri,
    this.siwcModel = '',
  });

  /// Empty by default: activates automatic `http://127.0.0.1:<port>/auth/callback`
  /// for Supabase OAuth providers (e.g. Sign in with Google).
  static const String defaultAuthRedirectUri = '';

  /// Empty by default: activates automatic `http://127.0.0.1:<port>/auth/callback`.
  static const String defaultSiwcRedirectUri = '';

  factory EnvironmentConfig.fromDartDefines() {
    const String env = String.fromEnvironment('APP_ENV', defaultValue: 'dev');
    const String url = String.fromEnvironment('SUPABASE_URL', defaultValue: '');
    const String anonKey = String.fromEnvironment(
      'SUPABASE_ANON_KEY',
      defaultValue: '',
    );
    const String authRedirect = String.fromEnvironment(
      'AUTH_REDIRECT_URI',
      defaultValue: defaultAuthRedirectUri,
    );
    const String googleWebId = String.fromEnvironment(
      'GOOGLE_WEB_CLIENT_ID',
      defaultValue: '',
    );
    const String siwcId = String.fromEnvironment(
      'SIWC_CLIENT_ID',
      defaultValue: '',
    );
    const String siwcRedirect = String.fromEnvironment(
      'SIWC_REDIRECT_URI',
      defaultValue: defaultSiwcRedirectUri,
    );
    const String siwcModel = String.fromEnvironment(
      'SIWC_MODEL',
      defaultValue: '',
    );
    return EnvironmentConfig(
      environment: AppEnvironment.parse(env),
      supabaseUrl: url.trim(),
      supabaseAnonKey: anonKey.trim(),
      authRedirectUri: authRedirect.trim(),
      googleWebClientId: googleWebId.trim(),
      siwcClientId: siwcId.trim(),
      siwcRedirectUri: siwcRedirect.trim(),
      siwcModel: siwcModel.trim(),
    );
  }

  final AppEnvironment environment;
  final String supabaseUrl;
  final String supabaseAnonKey;
  final String authRedirectUri;
  final String googleWebClientId;
  final String siwcClientId;
  final String siwcRedirectUri;
  final String siwcModel;

  /// True only when a cloud backend URL and public anon key are provided.
  bool get hasCloudBackend =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// True when a public Google OAuth Web Client ID is supplied for native
  /// Android/iOS Sign in with Google (`grant_type=id_token`).
  bool get hasGoogleWebClientId => googleWebClientId.isNotEmpty;

  /// True when a public Sign in with ChatGPT OAuth Client ID is supplied.
  bool get hasSiwcClient => siwcClientId.isNotEmpty;
}
