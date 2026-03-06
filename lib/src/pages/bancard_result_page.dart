import 'package:flutter/material.dart';

import '../models/bancard_payment_result.dart';
import '../widgets/bancard_result_widget.dart';

/// A full-page display of a Bancard payment result.
///
/// Wraps [BancardResultWidget] in a [Scaffold] with an AppBar.
///
/// ```dart
/// Navigator.push(context, MaterialPageRoute(
///   builder: (_) => BancardResultPage(
///     result: paymentResult,
///     onDone: () => Navigator.popUntil(context, (r) => r.isFirst),
///   ),
/// ));
/// ```
class BancardResultPage extends StatelessWidget {
  /// The payment result to display.
  final BancardPaymentResult result;

  /// Callback when "Done" is pressed.
  final VoidCallback? onDone;

  /// Callback when "Retry" is pressed.
  final VoidCallback? onRetry;

  /// AppBar title.
  final String title;

  /// Optional custom widget for success state.
  final Widget? customSuccessWidget;

  /// Optional custom widget for failed state.
  final Widget? customFailedWidget;

  /// Creates a new [BancardResultPage].
  const BancardResultPage({
    super.key,
    required this.result,
    this.onDone,
    this.onRetry,
    this.title = 'Payment Result',
    this.customSuccessWidget,
    this.customFailedWidget,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        automaticallyImplyLeading: false,
      ),
      body: Center(
        child: SingleChildScrollView(
          child: BancardResultWidget(
            result: result,
            onDone: onDone,
            onRetry: onRetry,
            customSuccessWidget: customSuccessWidget,
            customFailedWidget: customFailedWidget,
          ),
        ),
      ),
    );
  }
}
