/// Phone rules, the same as in the backend (`app/Rules/PhoneNumber.php`).
class PhoneNumber {
  PhoneNumber._();

  static const maxLength = 25;

  static final _pattern = RegExp(
    r'^(?:\+?[0-9]+(?:[ -][0-9]+)*'
    r'|(?:\+?[0-9]{1,4}[ -]?)?\([0-9]{1,5}\)[ -]?[0-9]+(?:[ -][0-9]+)*)$',
  );

  /// Turns the special spaces some keyboards and contacts use into normal ones.
  static String normalize(String? value) => (value ?? '')
      .replaceAll('\u00A0', ' ')
      .replaceAll('\u202F', ' ')
      .trim();

  /// [value] must already be normalized.
  static bool isValid(String value) {
    if (value.length > maxLength || !_pattern.hasMatch(value)) return false;
    final digits = value.replaceAll(RegExp('[^0-9]'), '').length;
    return digits >= 7 && digits <= 15;
  }
}