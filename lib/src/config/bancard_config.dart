import '../models/bancard_environment.dart';

/// Configuration for Bancard VPOS 2.0 integration.
///
/// Contains the public and private keys provided by Bancard
/// and the target environment.
///
/// **Security Warning:** The [privateKey] should NEVER be exposed in
/// production apps distributed via Play Store / App Store. For public apps,
/// use a backend to generate the `process_id`. This package is suitable
/// for enterprise/internal apps or when paired with a backend proxy.
///
/// ```dart
/// final config = BancardConfig(
///   publicKey: 'your_public_key',
///   privateKey: 'your_private_key',
///   environment: BancardEnvironment.sandbox,
/// );
/// ```
class BancardConfig {
  /// Public key provided by Bancard.
  final String publicKey;

  /// Private key provided by Bancard.
  ///
  /// **Warning:** Do NOT embed this in public-facing production apps.
  final String privateKey;

  /// Target environment. Defaults to [BancardEnvironment.sandbox].
  final BancardEnvironment environment;

  /// Creates a new [BancardConfig].
  const BancardConfig({
    required this.publicKey,
    required this.privateKey,
    this.environment = BancardEnvironment.sandbox,
  });
}
