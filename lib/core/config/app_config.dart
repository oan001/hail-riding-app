enum AppEnvironment {
  mock,
  staging,
  production;

  static AppEnvironment parse(String value) => AppEnvironment.values.firstWhere(
        (e) => e.name == value.trim().toLowerCase(),
        orElse: () => AppEnvironment.mock,
      );
}

class AppConfig {
  const AppConfig({
    required this.environment,
    required this.apiBaseUrl,
    required this.socketUrl,
    this.connectTimeout = const Duration(seconds: 10),
    this.receiveTimeout = const Duration(seconds: 15),
    this.maxRetries = 3,
    this.locationStaleAfter = const Duration(seconds: 10),
    this.socketHeartbeat = const Duration(seconds: 10),
  });

  /// Values come from `--dart-define` / `--dart-define-from-file=config/<env>.json`.
  factory AppConfig.fromEnvironment() {
    const env = String.fromEnvironment('APP_ENV', defaultValue: 'mock');
    const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
    const socketUrl = String.fromEnvironment('SOCKET_URL');
    final environment = AppEnvironment.parse(env);

    if (environment == AppEnvironment.mock) {
      return AppConfig(
        environment: environment,
        apiBaseUrl: apiBaseUrl.isEmpty ? 'https://mock.hail.local' : apiBaseUrl,
        socketUrl: socketUrl.isEmpty ? 'wss://mock.hail.local/ws' : socketUrl,
      );
    }
    if (apiBaseUrl.isEmpty || socketUrl.isEmpty) {
      throw StateError(
        'APP_ENV=$env needs API_BASE_URL and SOCKET_URL '
        '(use --dart-define-from-file=config/$env.json).',
      );
    }
    return AppConfig(
      environment: environment,
      apiBaseUrl: apiBaseUrl,
      socketUrl: socketUrl,
    );
  }

  final AppEnvironment environment;
  final String apiBaseUrl;
  final String socketUrl;
  final Duration connectTimeout;
  final Duration receiveTimeout;
  final int maxRetries;
  final Duration locationStaleAfter;
  final Duration socketHeartbeat;

  bool get useMockBackend => environment == AppEnvironment.mock;
}
