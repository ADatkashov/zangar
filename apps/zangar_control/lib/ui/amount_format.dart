String groupAmount(int amount) {
  final digits = '$amount';
  final grouped = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) grouped.write(' ');
    grouped.write(digits[i]);
  }
  return grouped.toString();
}

/// The single Control money formatter: tenge amounts group thousands with a
/// no-break space and end with the tenge sign (`42 580 000 ₸`), so a value never
/// wraps between digits or away from its sign. `null` is an honest absence (`—`).
String formatTenge(int? amount) {
  if (amount == null) return '—';
  final digits = amount.abs().toString();
  final buf = StringBuffer(amount < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write('\u00a0');
    buf.write(digits[i]);
  }
  return '$buf\u00a0$tengeSign';
}

const tengeSign = '₸';

/// Sign for an ISO currency code from the backend; an absent code means tenge, the platform currency.
String currencySymbol(String? code) => (code ?? 'KZT') == 'KZT' ? tengeSign : code!;
