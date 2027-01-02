import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  test('tenge amounts are grouped and cannot wrap', () {
    expect(zTenge(0), '0\u00A0₸');
    expect(zTenge(950), '950\u00A0₸');
    expect(zTenge(4000), '4\u00A0000\u00A0₸');
    expect(zTenge(1234567), '1\u00A0234\u00A0567\u00A0₸');
    expect(zTenge(-12500), '−12\u00A0500\u00A0₸');
    expect(zTenge(null), '—');
  });
}
