/// Represents a saved card (alias token) from Bancard VPOS.
///
/// Cards are identified by their [aliasToken] and can be used
/// for recurring charges without re-entering card details.
class BancardCard {
  /// Unique token identifying this saved card.
  final String aliasToken;

  /// Masked card number (e.g., '************1111').
  final String maskedNumber;

  /// Card expiration date.
  final String expirationDate;

  /// Card brand: 'visa', 'mastercard', 'amex', etc.
  final String brand;

  /// Card type: 'credit' or 'debit'.
  final String cardType;

  /// Creates a new [BancardCard].
  const BancardCard({
    required this.aliasToken,
    required this.maskedNumber,
    required this.expirationDate,
    required this.brand,
    required this.cardType,
  });

  /// Returns the last 4 digits of the card number.
  String get last4 => maskedNumber.length >= 4
      ? maskedNumber.substring(maskedNumber.length - 4)
      : maskedNumber;

  /// Returns a display-friendly brand name.
  String get brandDisplayName => switch (brand.toLowerCase()) {
        'visa' => 'Visa',
        'mastercard' => 'Mastercard',
        'amex' || 'american_express' => 'Amex',
        _ => brand,
      };

  /// Creates a [BancardCard] from a JSON map returned by Bancard API.
  factory BancardCard.fromJson(Map<String, dynamic> json) {
    return BancardCard(
      aliasToken: json['alias_token'] as String? ?? '',
      maskedNumber: json['card_masked_number'] as String? ?? '',
      expirationDate: json['expiration_date'] as String? ?? '',
      brand: json['card_brand'] as String? ?? '',
      cardType: json['card_type'] as String? ?? '',
    );
  }

  /// Converts to a JSON-compatible map.
  Map<String, dynamic> toJson() => {
        'alias_token': aliasToken,
        'card_masked_number': maskedNumber,
        'expiration_date': expirationDate,
        'card_brand': brand,
        'card_type': cardType,
      };

  @override
  String toString() =>
      'BancardCard(brand: $brand, last4: $last4, type: $cardType)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BancardCard &&
          runtimeType == other.runtimeType &&
          aliasToken == other.aliasToken;

  @override
  int get hashCode => aliasToken.hashCode;
}
