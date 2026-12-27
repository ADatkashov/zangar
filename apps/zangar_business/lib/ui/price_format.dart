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
