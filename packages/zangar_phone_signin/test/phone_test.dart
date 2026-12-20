import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

void main() {
  phoneFieldTests();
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

void phoneFieldTests() {
  test('pasted numbers in any form become the grouped national number', () {
    for (final raw in ['+7 (701) 123-45-67', '8 701 123 45 67', '77011234567', '701 123 45 67', '+77011234567']) {
      expect(formatNational(nationalDigits(raw, PhoneCountry.kz), PhoneCountry.kz), '701 123 45 67', reason: raw);
    }
    expect(formatNational('70112', PhoneCountry.kz), '701 12');
    expect(formatNational(nationalDigits('+996700123456', PhoneCountry.kg), PhoneCountry.kg), '700 12 34 56');
  });

  test('controller gives E.164 only for a complete number and follows the country', () {
    final c = PhoneFieldController();
    expect(c.country, PhoneCountry.kz);
    c.setRaw('701 123');
    expect(c.e164, isNull);
    c.setRaw('+77011234567');
    expect(c.e164, '+77011234567');
    c.setRaw('+996700123456');
    expect(c.country, PhoneCountry.kg);
    expect(c.e164, '+996700123456');
  });
}
