import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_client/auth/keystore_store.dart';
import 'package:zangar_client/auth/web_auth_browser.dart';
import 'package:zangar_client/config.dart';

void main() {
  group('WebAuthBrowser', () {
    test('returns the callback URI', () async {
      final b = WebAuthBrowser(authenticate: ({required url, required callbackUrlScheme}) async => 'zangar://callback?code=x&state=y');
      final r = await b.authorize(Uri.parse('https://idp/auth'), 'zangar');
      expect(r!.queryParameters['code'], 'x');
    });
    test('CANCELED becomes null (SDK: LoginCancelledException)', () async {
      final b = WebAuthBrowser(authenticate: ({required url, required callbackUrlScheme}) async => throw PlatformException(code: 'CANCELED'));
      expect(await b.authorize(Uri.parse('https://idp/auth'), 'zangar'), isNull);
    });
    test('other platform errors are not swallowed', () async {
      final b = WebAuthBrowser(authenticate: ({required url, required callbackUrlScheme}) async => throw PlatformException(code: 'FAILED'));
      expect(b.authorize(Uri.parse('https://idp/auth'), 'zangar'), throwsA(isA<PlatformException>()));
    });
  });

  test('KeystoreStore round-trips through flutter_secure_storage (platform channel mocked: Keystore itself needs a device)', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final s = KeystoreStore(const FlutterSecureStorage());
    await s.write('k', 'v');
    expect(await s.read('k'), 'v');
    await s.delete('k');
    expect(await s.read('k'), isNull);
  });

  test('configuration: DEV issuer, zangar-client, exact registered redirect, no secret field', () {
    final c = AppConfig.identity();
    expect(c.issuer, AppConfig.devIssuer);
    expect(c.clientId, 'zangar-client');
    expect(c.redirectUri, 'zangar://callback');
    expect(c.redirectUri.contains('*'), isFalse);
  });
}
