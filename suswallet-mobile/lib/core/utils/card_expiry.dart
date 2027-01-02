/// Expiry date rules for saved cards, the same as in the backend
/// (`app/Rules/CardNotExpired.php`).
class CardExpiry {
  CardExpiry._();

  static final _pattern = RegExp(r'^(0[1-9]|1[0-2])\/\d{2}$');

  /// Whether [value] is written as `MM/YY`.
  static bool isValid(String value) => _pattern.hasMatch(value);

  /// A card works until the last day of its expiry month.
  /// [value] must already be a valid `MM/YY`.
  static bool isExpired(String value, {DateTime? now}) {
    final today = now ?? DateTime.now();
    final [month, year] = value.split('/').map(int.parse).toList();
    // DateTime turns month 13 into January of the next year.
    return !today.isBefore(DateTime(2000 + year, month + 1));
  }
}
