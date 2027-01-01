import 'strings.dart';

String formatPrice(int v) {
  final digits = v.toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(' ');
    out.write(digits[i]);
  }
  return '$out ₸';
}

/// «128 заказов» of ref 33; [count] null when the server did not answer.
String orderCountText(String lang, int? count) {
  final n = count == null ? '—' : '$count';
  if (lang == 'kk') return '$n тапсырыс';
  if (lang == 'en') return '$n ${count == 1 ? 'order' : 'orders'}';
  final tens = (count ?? 0) % 100, ones = (count ?? 0) % 10;
  if (tens >= 11 && tens <= 14) return '$n заказов';
  if (ones == 1) return '$n заказ';
  if (ones >= 2 && ones <= 4) return '$n заказа';
  return '$n заказов';
}

/// The word after a count. [key] holds the forms joined by `|`: one|few|many for Russian, one|other for English,
/// a single form for Kazakh.
String pluralWord(Strings s, String key, int count) {
  final forms = s[key].split('|');
  if (forms.length == 1) return forms.first;
  if (s.lang != 'ru') return count == 1 ? forms.first : forms.last;
  final tens = count % 100, ones = count % 10;
  if (tens >= 11 && tens <= 14) return forms.last;
  if (ones == 1) return forms.first;
  return ones >= 2 && ones <= 4 ? forms[1] : forms.last;
}
