/// Result of a charge operation using a saved card (alias token).
///
/// This is returned by [BancardService.charge] when paying with
/// a previously registered card.
class BancardChargeResult {
  /// Whether the charge was approved by the issuer.
  final bool approved;

  /// Response status from Bancard ('success', 'error', etc.).
  final String status;

  /// Response code from the card issuer.
  final String? responseCode;

  /// Human-readable response description.
  final String? responseDescription;

  /// Authorization number from the issuer, if approved.
  final String? authorizationNumber;

  /// Ticket number for the transaction.
  final String? ticketNumber;

  /// Security information hash.
  final String? securityInformation;

  /// Creates a new [BancardChargeResult].
  const BancardChargeResult({
    required this.approved,
    required this.status,
    this.responseCode,
    this.responseDescription,
    this.authorizationNumber,
    this.ticketNumber,
    this.securityInformation,
  });

  /// Creates a [BancardChargeResult] from a JSON map returned by Bancard.
  factory BancardChargeResult.fromJson(Map<String, dynamic> json) {
    final confirmation = json['confirmation'] as Map<String, dynamic>? ?? {};
    final status = json['status'] as String? ?? 'error';
    return BancardChargeResult(
      approved: status == 'success',
      status: status,
      responseCode: confirmation['response_code']?.toString(),
      responseDescription: confirmation['response_description']?.toString(),
      authorizationNumber: confirmation['authorization_number']?.toString(),
      ticketNumber: confirmation['ticket_number']?.toString(),
      securityInformation: confirmation['security_information']?.toString(),
    );
  }

  /// Converts to a JSON-compatible map.
  Map<String, dynamic> toJson() => {
        'approved': approved,
        'status': status,
        'response_code': responseCode,
        'response_description': responseDescription,
        'authorization_number': authorizationNumber,
        'ticket_number': ticketNumber,
        'security_information': securityInformation,
      };

  @override
  String toString() =>
      'BancardChargeResult(approved: $approved, status: $status, '
      'authorizationNumber: $authorizationNumber)';
}
