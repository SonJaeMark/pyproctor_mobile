class AppConfig {
  /// Override for local testing:
  /// flutter run --dart-define=GATEWAY_URL=http://10.0.2.2:8000
  static const String gatewayUrl = String.fromEnvironment(
    'GATEWAY_URL',
    defaultValue: 'https://pyproctor-anti-cheat.onrender.com',
  );

  /// Render free-tier services can take 30s+ to wake up.
  static const Duration requestTimeout = Duration(seconds: 40);
}