import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_control/ui/amount_format.dart';

void main() {
  test('formatTenge groups with no-break spaces and ends with the tenge sign', () {
    expect(formatTenge(0), '0\u00a0₸');
    expect(formatTenge(999), '999\u00a0₸');
    expect(formatTenge(2500), '2\u00a0500\u00a0₸');
    expect(formatTenge(42580000), '42\u00a0580\u00a0000\u00a0₸');
    expect(formatTenge(-1234567), '-1\u00a0234\u00a0567\u00a0₸');
  });

  test('formatTenge never emits a breaking space and shows an honest dash for null', () {
    expect(formatTenge(1234567).contains(' '), isFalse);
    expect(formatTenge(null), '—');
  });
}
