import 'package:flutter/widgets.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_device/zangar_device.dart';

class _Session extends Fake implements IdentitySession {
  @override
  AuthState get state => AuthState.unauthenticated;
}

class _Lock extends AppLock {
  _Lock() : super(session: _Session(), store: InMemoryStore());

  bool _blocked = true;

  @override
  bool get locked => _blocked;

  void unlock() {
    _blocked = false;
    notifyListeners();
  }
}

void main() {
  const host = 'links.example.test';
  testWidgets('pending links wait for unlock, skip duplicates and clear on logout', (tester) async {
    final lock = _Lock();
    final auth = ValueNotifier(true);
    final opened = <Uri>[];
    final stop = installDeviceLinks(
      role: 'client', lock: lock, auth: auth, signedIn: () => auth.value,
      host: host, open: opened.add,
    )!;
    addTearDown(stop);
    Future<void> push(String id) async {
      await tester.binding.handlePushRouteInformation(
        RouteInformation(uri: Uri.https(host, '/client/orders/$id')),
      );
      await tester.pump();
    }

    await push('first');
    expect(opened, isEmpty);
    auth.value = false;
    lock.unlock();
    auth.value = true;
    await tester.pump();
    expect(opened, isEmpty);
    await push('second');
    await push('second');
    expect(opened.map(destinationBooking), ['second']);
  });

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
