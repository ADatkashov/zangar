/// A country the phone field can dial. Kazakhstan is the default.
class PhoneCountry {
  const PhoneCountry(this.iso, this.dial, this.length, this.groups, this.hint, {int? minLength}) : minLength = minLength ?? length;

  final String iso;

  /// Dial code with the "+": "+7".
  final String dial;

  /// National number length without a trunk prefix (the longest accepted for [international]).
  final int length;

  /// Shortest accepted length (equal to [length] for the listed countries).
  final int minLength;

  /// Digit group sizes used for the visual grouping, e.g. [3, 3, 2, 2].
  final List<int> groups;
  final String hint;

  static const kz = PhoneCountry('KZ', '+7', 10, [3, 3, 2, 2], '701 123 45 67');
  static const ru = PhoneCountry('RU', '+7', 10, [3, 3, 2, 2], '912 345 67 89');
  static const kg = PhoneCountry('KG', '+996', 9, [3, 2, 2, 2], '700 12 34 56');
  static const uz = PhoneCountry('UZ', '+998', 9, [2, 3, 2, 2], '90 123 45 67');
  static const all = [kz, ru, kg, uz];

  /// Any other country: the whole number after "+" is typed or pasted (E.164: up to 15 digits).
  static const international = PhoneCountry('INT', '+', 15, [3, 3, 3, 3, 3], '44 20 7946 0958', minLength: 8);
  bool get isInternational => iso == 'INT';

  /// The country a pasted or typed "+…" number belongs to; the picker's own countries first, anything else is international.
  static PhoneCountry detect(String raw, PhoneCountry current) {
    if (!raw.trimLeft().startsWith('+')) return current;
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return current;
    for (final c in [kg, uz, kz]) {
      if (digits.startsWith(c._dialDigits)) return c.dial == current.dial ? current : c;
    }
    return international;
  }

  String get _dialDigits => dial.substring(1);
}

/// Digits of the national number found in whatever was typed or pasted: "+7 (701) 123-45-67", "8 701 123 45 67",
/// "77011234567" and "701 123 45 67" all give "7011234567". Never longer than the country's number.
String nationalDigits(String raw, PhoneCountry country, {bool paste = true}) {
  var digits = raw.replaceAll(RegExp(r'\D'), '');
  if (country.isInternational) return digits.length > country.length ? digits.substring(0, country.length) : digits;
  final dial = country._dialDigits;
  final plus = raw.trimLeft().startsWith('+');
  if (country.dial == '+7') {
    // Pasted full numbers: "+7…", "7…" or the domestic "8…" with a trunk prefix. A single typed extra digit is never a prefix.
    final trunk = paste && digits.length > country.length && (digits.startsWith('7') || digits.startsWith('8'));
    if (trunk || (plus && digits.startsWith('7'))) {
      digits = digits.substring(1);
    }
  } else if (digits.startsWith(dial) && (plus || (paste && digits.length > country.length))) {
    digits = digits.substring(dial.length);
  }
  return digits.length > country.length ? digits.substring(0, country.length) : digits;
}

/// "7011234567" -> "701 123 45 67" (partial input is grouped as far as it goes).
String formatNational(String digits, PhoneCountry country) {
  final parts = <String>[];
  var at = 0;
  for (final size in country.groups) {
    if (at >= digits.length) break;
    final end = at + size < digits.length ? at + size : digits.length;
    parts.add(digits.substring(at, end));
    at = end;
  }
  return parts.join(' ');
}
