import '../localization/loc.dart';

/// Localized label for a server code (`prefix.code`), falling back to the raw code.
String codeLabel(Loc l, String prefix, String code) {
  final key = '$prefix.$code';
  final text = l[key];
  return text == key ? code : text;
}

String spaced(int v) {
  final digits = v.abs().toString();
  final b = StringBuffer(v < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) b.write(' ');
    b.write(digits[i]);
  }
  return b.toString();
}

String tenge(int v) => '${spaced(v)} ₸';

/// Basis points as a percent with one decimal (2220 -> 22.2%).
String bps(int v) => '${(v / 100).toStringAsFixed(1)}%';

/// Change against the previous period; null when there is nothing to compare with.
String? deltaPercent(int value, int previous) {
  if (previous <= 0) return null;
  final d = (value - previous) * 100 / previous;
  return '${d >= 0 ? '+' : ''}${d.toStringAsFixed(1)}%';
}

String shortDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

String dateTime(DateTime d) =>
    '${shortDate(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
