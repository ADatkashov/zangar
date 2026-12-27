import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_device/zangar_device.dart';

void main() {
  const host = 'links.example.test';
  for (final role in ['client', 'business', 'pro', 'control']) {
    test('$role accepts orders only on its configured HTTPS origin', () {
      final valid = Uri.https(host, '/$role/orders/order_1');
      expect(deviceDestination(valid, role, host), valid);
      expect(deviceDestination(valid, role, ''), isNull);
      for (final uri in [
        valid.replace(scheme: 'http'),
        valid.replace(host: 'other.example.test'),
        valid.replace(port: 8080),
        valid.replace(userInfo: 'x'),
        valid.replace(query: 'token=ignored'),
        valid.replace(fragment: 'ignore'),
        valid.replace(path: '/other/orders/o1'),
        valid.replace(path: '/$role/orders/one/two'),
        Uri.parse('https://$host/$role/orders/a%2Fb'),
        Uri.parse('zangar://callback?code=dummy'),
        Uri.parse('/$role/orders/order_1'),
      ]) {
        expect(deviceDestination(uri, role, host), isNull, reason: uri.toString());
      }
    });
    test('$role launcher action never carries order data', () {
      final shortcut = Uri.parse('/$role/inbox');
      expect(deviceDestination(shortcut, role, ''), role == 'control' ? isNull : equals(shortcut));
    });
  }

  test('only Control handles dispute routes', () {
    final uri = Uri.https(host, '/control/disputes/d-1');
    expect(deviceDestination(uri, 'control', host), uri);
    expect(deviceDestination(uri.replace(path: '/client/disputes/d-1'), 'client', host), isNull);
  });
}
