import 'strings.dart';

/// CLDR plural category used by the Pro strings: ru one/few/many, kk and en
/// one/many (kk nouns after a number stay singular, so both forms are equal).
String pluralForm(String lang, int n) {
  final a = n.abs();
  if (lang == 'ru') {
    if (a % 10 == 1 && a % 100 != 11) return 'One';
    if (a % 10 >= 2 && a % 10 <= 4 && !(a % 100 >= 12 && a % 100 <= 14)) {
      return 'Few';
    }
    return 'Many';
  }
  return a == 1 ? 'One' : 'Many';
}

extension StringsPlural on Strings {
  /// Looks up `<base>One|Few|Many` for [n] and fills `{n}`.
  String plural(String base, int n) =>
      this['$base${pluralForm(lang, n)}'].replaceAll('{n}', '$n');
}
