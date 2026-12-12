/// A saved funding card, mirroring the backend `PaymentCardResource`.
///
/// Only the last four digits are ever stored or shown, never a full number.
class PaymentCard {
  const PaymentCard({
    required this.id,
    required this.nickname,
    required this.brand,
    required this.lastFour,
    required this.expiry,
    required this.isDefault,
    this.maskedLabel,
    this.createdAt,
  });

  static const brandVisa = 'VISA';
  static const brandMastercard = 'MASTERCARD';
  static const brandTroy = 'TROY';

  /// Card networks accepted by the backend `CardBrand` enum.
  static const supportedBrands = [brandVisa, brandMastercard, brandTroy];

  final String id;
  final String nickname;

  /// One of [supportedBrands].
  final String brand;

  /// Kept as text so leading zeros survive (`"0424"`).
  final String lastFour;

  /// `MM/YY`, e.g. `08/28`.
  final String expiry;
  final bool isDefault;

  /// Server formatted label, e.g. `Campus Debit •••• 4242`.
  final String? maskedLabel;
  final DateTime? createdAt;

  String get displayLabel {
    final label = maskedLabel;
    return (label == null || label.isEmpty) ? '$nickname •••• $lastFour' : label;
  }

  String get brandLabel => labelForBrand(brand);

  static String labelForBrand(String brand) => switch (brand) {
        brandVisa => 'Visa',
        brandMastercard => 'Mastercard',
        brandTroy => 'Troy',
        _ => brand,
      };

  factory PaymentCard.fromJson(Map<String, dynamic> json) => PaymentCard(
        id: (json['id'] ?? '').toString(),
        nickname: (json['nickname'] ?? 'Card').toString(),
        brand: (json['brand'] ?? brandVisa).toString().toUpperCase(),
        lastFour: (json['last_four'] ?? '0000').toString(),
        expiry: (json['expiry'] ?? '').toString(),
        isDefault: json['is_default'] == true,
        maskedLabel: json['masked_label']?.toString(),
        createdAt: DateTime.tryParse((json['created_at'] ?? '').toString())
            ?.toLocal(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'nickname': nickname,
        'brand': brand,
        'last_four': lastFour,
        'expiry': expiry,
        'is_default': isDefault,
        'masked_label': displayLabel,
        'created_at': createdAt?.toUtc().toIso8601String(),
      };
}
