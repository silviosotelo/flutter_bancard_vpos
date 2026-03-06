import 'package:flutter/material.dart';

import '../config/bancard_config.dart';
import '../models/bancard_card.dart';
import '../models/bancard_charge_result.dart';
import '../models/bancard_payment_result.dart';
import '../services/bancard_service.dart';
import '../widgets/bancard_card_selector.dart';
import '../widgets/bancard_result_widget.dart';
import '../widgets/bancard_webview.dart';

/// Complete checkout page for Bancard VPOS 2.0 payments.
///
/// This page handles the full payment flow:
/// 1. Shows saved cards (if [userId] is provided)
/// 2. Allows selecting a saved card or adding a new one
/// 3. Processes the payment via WebView (new card) or API (saved card)
/// 4. Displays the result
///
/// Returns a [BancardPaymentResult] via [Navigator.pop].
///
/// ```dart
/// final result = await Navigator.push<BancardPaymentResult>(
///   context,
///   MaterialPageRoute(builder: (_) => BancardCheckoutPage(
///     config: config,
///     shopProcessId: 123456,
///     amount: 150000,
///     description: 'Order #123',
///     userId: 42,
///   )),
/// );
/// if (result?.isSuccess == true) { /* success */ }
/// ```
class BancardCheckoutPage extends StatefulWidget {
  /// Bancard configuration.
  final BancardConfig config;

  /// Unique process ID for this transaction.
  final int shopProcessId;

  /// Amount to charge.
  final double amount;

  /// Transaction description.
  final String description;

  /// Currency code. Defaults to 'PYG'.
  final String currency;

  /// User ID to load saved cards. If null, only new card flow is shown.
  final int? userId;

  /// Additional data for the transaction.
  final String? additionalData;

  /// AppBar title.
  final String title;

  /// Optional loading widget.
  final Widget? loadingWidget;

  /// Creates a new [BancardCheckoutPage].
  const BancardCheckoutPage({
    super.key,
    required this.config,
    required this.shopProcessId,
    required this.amount,
    required this.description,
    this.currency = 'PYG',
    this.userId,
    this.additionalData,
    this.title = 'Payment',
    this.loadingWidget,
  });

  @override
  State<BancardCheckoutPage> createState() => _BancardCheckoutPageState();
}

enum _CheckoutStep { selectCard, webView, processing, result }

class _BancardCheckoutPageState extends State<BancardCheckoutPage> {
  late final BancardService _service;

  _CheckoutStep _step = _CheckoutStep.selectCard;
  BancardCard? _selectedCard;
  String? _processId;
  BancardPaymentResult? _result;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = BancardService(widget.config);

    // If no userId, go directly to WebView with new card
    if (widget.userId == null) {
      _initNewCardPayment();
    }
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  /// Initializes a new card payment via WebView.
  Future<void> _initNewCardPayment() async {
    setState(() {
      _step = _CheckoutStep.processing;
      _error = null;
    });

    try {
      final processId = await _service.initSingleBuy(
        shopProcessId: widget.shopProcessId,
        amount: widget.amount,
        description: widget.description,
        currency: widget.currency,
        additionalData: widget.additionalData,
      );
      if (mounted) {
        setState(() {
          _processId = processId;
          _step = _CheckoutStep.webView;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _step = _CheckoutStep.result;
          _result = BancardPaymentResult(
            status: BancardPaymentStatus.failed,
            responseDescription: 'Failed to initialize payment: $e',
          );
        });
      }
    }
  }

  /// Charges a saved card directly via API (no WebView needed).
  Future<void> _chargeSelectedCard() async {
    if (_selectedCard == null) return;

    setState(() {
      _step = _CheckoutStep.processing;
      _error = null;
    });

    try {
      final chargeResult = await _service.charge(
        shopProcessId: widget.shopProcessId,
        amount: widget.amount,
        aliasToken: _selectedCard!.aliasToken,
        description: widget.description,
        currency: widget.currency,
      );

      if (mounted) {
        setState(() {
          _result = BancardPaymentResult(
            status: chargeResult.approved
                ? BancardPaymentStatus.success
                : BancardPaymentStatus.failed,
            processId: widget.shopProcessId.toString(),
            authorizationNumber: chargeResult.authorizationNumber,
            ticketNumber: chargeResult.ticketNumber,
            responseCode: chargeResult.responseCode,
            responseDescription: chargeResult.responseDescription,
            amount: widget.amount,
            currency: widget.currency,
          );
          _step = _CheckoutStep.result;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _result = BancardPaymentResult(
            status: BancardPaymentStatus.failed,
            responseDescription: 'Charge failed: $e',
          );
          _step = _CheckoutStep.result;
        });
      }
    }
  }

  /// Handles the WebView result.
  void _onWebViewResult(BancardPaymentResult result) {
    if (mounted) {
      setState(() {
        _result = result;
        _step = _CheckoutStep.result;
      });
    }
  }

  /// Formats the amount for display.
  String _formatAmount() {
    final formatted = widget.amount.toStringAsFixed(
      widget.currency == 'PYG' ? 0 : 2,
    );
    // Simple thousands separator
    final parts = formatted.split('.');
    final intPart = parts[0].replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]}.',
    );
    return widget.currency == 'PYG'
        ? '₲ $intPart'
        : '${widget.currency} $intPart${parts.length > 1 ? ',${parts[1]}' : ''}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        leading: _step == _CheckoutStep.result
            ? null
            : IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(
                  context,
                  const BancardPaymentResult(
                    status: BancardPaymentStatus.cancelled,
                  ),
                ),
              ),
        automaticallyImplyLeading: _step != _CheckoutStep.result,
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    switch (_step) {
      case _CheckoutStep.selectCard:
        return _buildCardSelection();
      case _CheckoutStep.webView:
        return _buildWebView();
      case _CheckoutStep.processing:
        return _buildProcessing();
      case _CheckoutStep.result:
        return _buildResult();
    }
  }

  Widget _buildCardSelection() {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Amount display
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer.withOpacity(0.3),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Text(
                  'Total',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.textTheme.bodySmall?.color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _formatAmount(),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.description,
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Card selector
          if (widget.userId != null) ...[
            Text(
              'Select payment method',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            BancardCardSelector(
              config: widget.config,
              userId: widget.userId!,
              selectedCard: _selectedCard,
              onCardSelected: (card) =>
                  setState(() => _selectedCard = card),
              onAddNewCard: _initNewCardPayment,
              addNewCardLabel: 'Pay with new card',
            ),
            const SizedBox(height: 16),

            // Pay button (only for saved cards)
            if (_selectedCard != null)
              ElevatedButton(
                onPressed: _chargeSelectedCard,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text('Pay ${_formatAmount()}'),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildWebView() {
    if (_processId == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return BancardWebView(
      config: widget.config,
      processId: _processId!,
      iframeType: BancardIframeType.checkout,
      onResult: _onWebViewResult,
      loadingWidget: widget.loadingWidget,
    );
  }

  Widget _buildProcessing() {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          widget.loadingWidget ?? const CircularProgressIndicator(),
          const SizedBox(height: 24),
          Text(
            'Processing payment...',
            style: theme.textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }

  Widget _buildResult() {
    return Center(
      child: SingleChildScrollView(
        child: BancardResultWidget(
          result: _result ??
              const BancardPaymentResult(
                status: BancardPaymentStatus.failed,
              ),
          onDone: () => Navigator.pop(context, _result),
          onRetry: _result?.isFailed == true
              ? () {
                  setState(() {
                    _step = widget.userId != null
                        ? _CheckoutStep.selectCard
                        : _CheckoutStep.processing;
                    _result = null;
                    _processId = null;
                    _selectedCard = null;
                  });
                  if (widget.userId == null) {
                    _initNewCardPayment();
                  }
                }
              : null,
        ),
      ),
    );
  }
}
