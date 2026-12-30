import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_client/config.dart';

void main() {
  test('sign-in asks for the name and phone scopes the salon contact needs, and nothing else', () {
    expect(AppConfig.scopes, ['openid', 'zangar-profile', 'zangar-phone']);
  });
}
