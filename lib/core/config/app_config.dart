/// Global app configuration for Braketly.
class AppConfig {
  AppConfig._();

  static const String appName = 'Braketly';

  /// When true, the app uses local mock repositories (shared_preferences).
  static const bool useMockBackend = true;

  /// ASP.NET Core API base URL (Phase 2). 10.0.2.2 = host machine from the
  /// Android emulator. Override with --dart-define=API_BASE_URL=...
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:5000',
  );
}
