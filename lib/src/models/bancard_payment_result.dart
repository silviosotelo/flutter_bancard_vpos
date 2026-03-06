/// Status of a Bancard payment operation.
enum BancardPaymentStatus {
  /// Payment completed successfully.
  success,

  /// Payment failed (rejected, error, etc.).
  failed,

  /// User cancelled the payment.
  cancelled,
}

/// Result of a Bancard payment operation.
///
/// Contains the payment status and optional metadata returned by Bancard.
class BancardPaymentResult {
  /// Overall payment status.
  final BancardPaymentStatus status;

  /// Bancard process ID for this transaction.
  final String? processId;

  /// Authorization number from the card issuer.
  final String? authorizationNumber;

  /// Ticket number for the transaction.
  final String? ticketNumber;

  /// Response code from Bancard.
  final String? responseCode;

  /// Human-readable response description.
  final String? responseDescription;

  /// Amount charged.
  final double? amount;

  /// Currency code (e.g., 'PYG', 'USD').
  final String? currency;

  /// Creates a new [BancardPaymentResult].
  const BancardPaymentResult({
    required this.status,
    this.processId,
    this.authorizationNumber,
    this.ticketNumber,
    this.responseCode,
    this.responseDescription,
    this.amount,
    this.currency,
  });

  /// Whether the payment was successful.
  bool get isSuccess => status == BancardPaymentStatus.success;

  /// Whether the payment failed.
  bool get isFailed => status == BancardPaymentStatus.failed;

  /// Whether the user cancelled.
  bool get isCancelled => status == BancardPaymentStatus.cancelled;

  /// Creates a [BancardPaymentResult] from a JSON map.
  factory BancardPaymentResult.fromJson(Map<String, dynamic> json) {
    final statusStr = json['status'] as String? ?? '';
    final BancardPaymentStatus status;
    switch (statusStr) {
      case 'success':
        status = BancardPaymentStatus.success;
      case 'cancelled':
      case 'cancel':
        status = BancardPaymentStatus.cancelled;
      default:
        status = BancardPaymentStatus.failed;
    }
    return BancardPaymentResult(
      status: status,
      processId: json['process_id']?.toString(),
      authorizationNumber: json['authorization_number']?.toString(),
      ticketNumber: json['ticket_number']?.toString(),
      responseCode: json['response_code']?.toString(),
      responseDescription: json['response_description']?.toString(),
      amount: json['amount'] != null
          ? double.tryParse(json['amount'].toString())
          : null,
      currency: json['currency']?.toString(),
    );
  }

  /// Converts to a JSON-compatible map.
  Map<String, dynamic> toJson() => {
        'status': status.name,
        'process_id': processId,
        'authorization_number': authorizationNumber,
        'ticket_number': ticketNumber,
        'response_code': responseCode,
        'response_description': responseDescription,
        'amount': amount,
        'currency': currency,
      };

  @override
  String toString() =>
      'BancardPaymentResult(status: $status, processId: $processId, '
      'authorizationNumber: $authorizationNumber)';
}
