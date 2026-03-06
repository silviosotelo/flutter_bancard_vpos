/// Bancard VPOS environment configuration.
///
/// Use [sandbox] for development and testing, [production] for live payments.
///
/// ```dart
/// final config = BancardConfig(
///   publicKey: 'your_public_key',
///   privateKey: 'your_private_key',
///   environment: BancardEnvironment.sandbox,
/// );
/// ```
enum BancardEnvironment {
  /// Sandbox environment for testing.
  /// Base URL: `https://vpos.infonet.com.py:8888`
  sandbox,

  /// Production environment for live payments.
  /// Base URL: `https://vpos.infonet.com.py`
  production;

  /// Returns the base URL for the selected environment.
  String get baseUrl => switch (this) {
        sandbox => 'https://vpos.infonet.com.py:8888',
        production => 'https://vpos.infonet.com.py',
      };
}
