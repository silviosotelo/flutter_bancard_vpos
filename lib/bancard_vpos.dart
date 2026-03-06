/// Flutter package for Bancard VPOS 2.0 payments (Paraguay).
///
/// Supports single buy payments, recurring payments with saved cards,
/// and native card management. No backend required.
///
/// ## Quick Start
///
/// ```dart
/// import 'package:bancard_vpos/bancard_vpos.dart';
///
/// final config = BancardConfig(
///   publicKey: 'your_public_key',
///   privateKey: 'your_private_key',
///   environment: BancardEnvironment.sandbox,
/// );
///
/// // Navigate to checkout
/// final result = await Navigator.push<BancardPaymentResult>(
///   context,
///   MaterialPageRoute(builder: (_) => BancardCheckoutPage(
///     config: config,
///     shopProcessId: 12345,
///     amount: 150000,
///     description: 'Order #123',
///   )),
/// );
/// ```
library bancard_vpos;

// Config
export 'src/config/bancard_config.dart';

// Models
export 'src/models/bancard_card.dart';
export 'src/models/bancard_charge_result.dart';
export 'src/models/bancard_environment.dart';
export 'src/models/bancard_payment_result.dart';

// Services
export 'src/services/bancard_service.dart';

// Pages
export 'src/pages/bancard_checkout_page.dart';
export 'src/pages/bancard_result_page.dart';
export 'src/pages/bancard_card_management_page.dart';

// Widgets (public)
export 'src/widgets/bancard_card_selector.dart';
export 'src/widgets/bancard_result_widget.dart';
// NOTE: BancardWebView is intentionally NOT exported (internal use only)
