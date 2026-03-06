import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import '../models/bancard_payment_result.dart';

/// A widget that displays the result of a Bancard payment operation
/// with Lottie animations for success and failure states.
///
/// Can be embedded in any page or flow. For a full-page version,
/// use [BancardResultPage].
///
/// ```dart
/// BancardResultWidget(
///   result: paymentResult,
///   onDone: () => Navigator.pop(context),
///   onRetry: () => _retryPayment(),
/// )
/// ```
class BancardResultWidget extends StatefulWidget {
  /// The payment result to display.
  final BancardPaymentResult result;

  /// Callback when "Done" / "Accept" is pressed.
  final VoidCallback? onDone;

  /// Callback when "Retry" is pressed (shown only on failure).
  final VoidCallback? onRetry;

  /// Optional custom widget for success state (overrides animation).
  final Widget? customSuccessWidget;

  /// Optional custom widget for failed state (overrides animation).
  final Widget? customFailedWidget;

  /// Optional custom widget for cancelled state (overrides animation).
  final Widget? customCancelledWidget;

  /// Optional custom Lottie asset path for success animation.
  /// If null, uses the built-in package animation.
  ///
  /// Example with your own asset:
  /// ```dart
  /// BancardResultWidget(
  ///   result: result,
  ///   successAnimationAsset: 'assets/my_success.json',
  /// )
  /// ```
  final String? successAnimationAsset;

  /// Optional custom Lottie asset path for failed animation.
  /// If null, uses the built-in package animation.
  final String? failedAnimationAsset;

  /// Size of the Lottie animation. Defaults to 180x180.
  final double animationSize;

  /// Whether the Lottie animation should repeat. Defaults to false.
  final bool repeatAnimation;

  /// Label for the done button.
  final String doneLabel;

  /// Label for the retry button.
  final String retryLabel;

  /// Creates a new [BancardResultWidget].
  const BancardResultWidget({
    super.key,
    required this.result,
    this.onDone,
    this.onRetry,
    this.customSuccessWidget,
    this.customFailedWidget,
    this.customCancelledWidget,
    this.successAnimationAsset,
    this.failedAnimationAsset,
    this.animationSize = 180,
    this.repeatAnimation = false,
    this.doneLabel = 'Done',
    this.retryLabel = 'Retry',
  });

  @override
  State<BancardResultWidget> createState() => _BancardResultWidgetState();
}

class _BancardResultWidgetState extends State<BancardResultWidget>
    with TickerProviderStateMixin {
  late final AnimationController _lottieController;
  late final AnimationController _fadeController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();

    _lottieController = AnimationController(vsync: this);

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.15),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOutCubic,
    ));

    // Start text fade-in after a delay so the Lottie animation plays first
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) _fadeController.forward();
    });
  }

  @override
  void dispose() {
    _lottieController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  static const _packageName = 'bancard_vpos';

  String get _successAsset =>
      widget.successAnimationAsset ?? 'assets/payment_success.json';

  String get _failedAsset =>
      widget.failedAnimationAsset ?? 'assets/payment_failed.json';

  bool get _isCustomSuccessAsset => widget.successAnimationAsset != null;
  bool get _isCustomFailedAsset => widget.failedAnimationAsset != null;

  Widget _buildLottieAnimation() {
    final String assetPath;
    final String? package;

    switch (widget.result.status) {
      case BancardPaymentStatus.success:
        assetPath = _successAsset;
        package = _isCustomSuccessAsset ? null : _packageName;
      case BancardPaymentStatus.failed:
      case BancardPaymentStatus.cancelled:
        assetPath = _failedAsset;
        package = _isCustomFailedAsset ? null : _packageName;
    }

    return SizedBox(
      width: widget.animationSize,
      height: widget.animationSize,
      child: Lottie.asset(
        assetPath,
        package: package,
        controller: _lottieController,
        onLoaded: (composition) {
          _lottieController.duration = composition.duration;
          if (widget.repeatAnimation) {
            _lottieController.repeat();
          } else {
            _lottieController.forward();
          }
        },
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) {
          return _buildFallbackIcon();
        },
      ),
    );
  }

  Widget _buildFallbackIcon() {
    final IconData icon;
    final Color iconColor;

    switch (widget.result.status) {
      case BancardPaymentStatus.success:
        icon = Icons.check_circle_outline;
        iconColor = Colors.green;
      case BancardPaymentStatus.failed:
        icon = Icons.error_outline;
        iconColor = Theme.of(context).colorScheme.error;
      case BancardPaymentStatus.cancelled:
        icon = Icons.cancel_outlined;
        iconColor = Theme.of(context).colorScheme.secondary;
    }

    return Icon(icon, size: widget.animationSize * 0.6, color: iconColor);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Custom widgets take full priority
    if (widget.result.isSuccess && widget.customSuccessWidget != null) {
      return widget.customSuccessWidget!;
    }
    if (widget.result.isFailed && widget.customFailedWidget != null) {
      return widget.customFailedWidget!;
    }
    if (widget.result.isCancelled && widget.customCancelledWidget != null) {
      return widget.customCancelledWidget!;
    }

    final String title;
    final String subtitle;

    switch (widget.result.status) {
      case BancardPaymentStatus.success:
        title = 'Payment Successful';
        subtitle = widget.result.authorizationNumber != null
            ? 'Authorization: ${widget.result.authorizationNumber}'
            : 'Your payment has been processed.';
      case BancardPaymentStatus.failed:
        title = 'Payment Failed';
        subtitle = widget.result.responseDescription ??
            'The payment could not be processed.';
      case BancardPaymentStatus.cancelled:
        title = 'Payment Cancelled';
        subtitle = 'The operation was cancelled.';
    }

    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Lottie animation
          _buildLottieAnimation(),
          const SizedBox(height: 24),

          // Text + buttons with fade-in slide-up
          SlideTransition(
            position: _slideAnimation,
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.textTheme.bodySmall?.color,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  if (widget.result.processId != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Process ID: ${widget.result.processId}',
                      style: theme.textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 32),

                  // Retry button (failure only)
                  if (widget.result.isFailed && widget.onRetry != null) ...[
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: widget.onRetry,
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(widget.retryLabel),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Done button
                  if (widget.onDone != null)
                    SizedBox(
                      width: double.infinity,
                      child: widget.result.isSuccess
                          ? ElevatedButton(
                              onPressed: widget.onDone,
                              style: ElevatedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: Text(widget.doneLabel),
                            )
                          : OutlinedButton(
                              onPressed: widget.onDone,
                              style: OutlinedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: Text(widget.doneLabel),
                            ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
