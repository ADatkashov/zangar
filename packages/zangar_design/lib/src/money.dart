/// Whole tenge as shown in all three languages: groups of three and the ₸ sign, joined by non-breaking spaces so an
/// amount never wraps in the middle. `null` (no value from the server) is a dash, never zero.
String zTenge(int? amount) {
  if (amount == null) return '—';
  final digits = amount.abs().toString();
  final out = StringBuffer(amount < 0 ? '−' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write('\u00A0');
    out.write(digits[i]);
  }
  out.write('\u00A0₸');
  return out.toString();
}
