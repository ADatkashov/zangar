import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

void main() {
  test('Kazakhstan style input becomes E.164, anything else needs its +', () {
    expect(normalizePhone('8 701 123 45 67'), '+77011234567');
    expect(normalizePhone('701 123 45 67'), '+77011234567');
    expect(normalizePhone('+7 (701) 123-45-67'), '+77011234567');
    expect(normalizePhone('77011234567'), '+77011234567');
    expect(normalizePhone('+44 20 7946 0958'), '+442079460958');
    expect(normalizePhone('12345'), isNull);
    expect(normalizePhone(''), isNull);
    expect(normalizePhone('abc'), isNull);
  });

  test('the displayed number is masked', () {
    expect(maskPhone('+77011234567'), '+7 ••• ••• •• 67');
    expect(maskPhone('+7'), '+7');
  });
}
