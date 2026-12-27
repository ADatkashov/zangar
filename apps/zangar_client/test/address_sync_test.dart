import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_client/booking/http_backend.dart';
import 'package:zangar_client/shell/address_book.dart';

import 'package:zangar_identity/zangar_identity.dart';

import 'denied_backend.dart';

/// Contract-level double of `/api/v1/me/addresses` (services/home-services/api/openapi.yaml). The real server is covered by
/// AddressApiTest (Java, PostgreSQL) and the DEV smoke; this proves the client maps the wire format and keeps the server as truth.
class FakeAddressServer implements AddressApi {
  final byUser = <String, Map<String, SavedAddress>>{};
  String user = 'u1';
  bool offline = false;
  int limit = 10;

  Map<String, SavedAddress> get mine => byUser.putIfAbsent(user, () => {});

  @override
  Future<List<SavedAddress>> listAddresses() async {
    if (offline) throw Exception('offline');
    return mine.values.toList();
  }

  @override
  Future<void> putAddress(SavedAddress a) async {
    if (offline) throw Exception('offline');
    if (!mine.containsKey(a.id) && mine.length >= limit) throw const AddressLimitReached();
    mine[a.id] = a;
  }

  @override
  Future<void> deleteAddress(String id) async {
    if (offline) throw Exception('offline');
    mine.remove(id);
  }
}

void main() {
  test('a saved address follows the account to a new phone', () async {
    final server = FakeAddressServer();
    final phoneA = AddressBook(store: InMemoryStore(), remote: server);
    expect(await phoneA.save(label: 'Дом', street: 'Абая 10', apartment: '5'), AddressSave.saved);
    await phoneA.clear(); // sign-out wipes the cache only

    final phoneB = AddressBook(store: InMemoryStore(), remote: server);
    expect(phoneB.items, isEmpty);
    await phoneB.sync();
    expect(phoneB.items.single.street, 'Абая 10');
    expect(phoneB.items.single.apartment, '5');
  });

  test('another account never sees the addresses', () async {
    final server = FakeAddressServer();
    final a = AddressBook(remote: server);
    await a.save(label: '', street: 'Секрет 1');
    server.user = 'u2';
    final b = AddressBook(remote: server);
    await b.sync();
    expect(b.items, isEmpty);
  });

  test('offline: nothing is saved or deleted locally, the cache is shown with a notice', () async {
    final server = FakeAddressServer();
    final store = InMemoryStore();
    final book = AddressBook(store: store, remote: server);
    await book.save(label: '', street: 'Абая 10');
    final id = book.items.single.id;
    server.offline = true;
    expect(await book.save(label: '', street: 'Новый'), AddressSave.failed);
    expect(await book.remove(id), isFalse);
    expect(book.items.length, 1);
    await book.sync();
    expect(book.syncFailed, isTrue);
    expect(book.items.length, 1);
    server.offline = false;
    await book.sync();
    expect(book.syncFailed, isFalse);
  });

  test('server limit is reported and the server list wins after sync (deleted elsewhere)', () async {
    final server = FakeAddressServer()..limit = 1;
    final book = AddressBook(remote: server);
    expect(await book.save(label: '', street: 'Один'), AddressSave.saved);
    server.limit = 0;
    expect(await book.save(label: '', street: 'Два'), AddressSave.limit);
    server.mine.clear(); // deleted on another device
    await book.sync();
    expect(book.items, isEmpty);
  });

  test('addresses saved by an older version (local ids) are uploaded once', () async {
    final server = FakeAddressServer();
    final store = InMemoryStore();
    await store.write(AddressBook.storeKey, jsonEncode([
      {'id': '1700000000000000-0', 'label': 'Дом', 'street': 'Старая 1', 'apartment': ''},
    ]));
    final book = AddressBook(store: store, remote: server);
    await book.load();
    await book.sync();
    expect(server.mine.values.single.street, 'Старая 1');
    expect(RegExp(r'^[0-9a-f-]{36}$').hasMatch(book.items.single.id), isTrue);
    await book.sync();
    expect(server.mine.length, 1); // not duplicated
  });

  test('newId is a valid UUID v4', () {
    final id = AddressBook.newId();
    expect(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch(id), isTrue);
    expect(AddressBook.newId(), isNot(id));
  });

  for (final status in [401, 403]) {
    test('address operations propagate HTTP $status without treating it as a limit', () async {
      final (api, denied) = deniedBackend(status);
      const address = SavedAddress(id: 'a1', label: 'Home', street: 'Main');
      await expectLater(api.listAddresses(), denied);
      await expectLater(api.putAddress(address), denied);
      await expectLater(api.deleteAddress(address.id), denied);
    });
  }

  test('cache includes the ID while PUT sends only complete map points and address fields', () async {
    final bodies = <Object?>[];
    final api = HttpBackend(baseUrl: 'https://x.test', send: (build) async {
      final request = build() as http.Request;
      expect(request.url.path, '/api/v1/me/addresses/a1');
      bodies.add(jsonDecode(request.body));
      return http.Response('{}', 200);
    });
    const address = SavedAddress(id: 'a1', label: 'Home', street: 'Main', latitude: 43.2, longitude: 76.9, entrance: '2', floor: '3', comment: 'Bell');
    final fields = {'label': 'Home', 'street': 'Main', 'apartment': '', 'latitude': 43.2, 'longitude': 76.9, 'entrance': '2', 'floor': '3', 'comment': 'Bell'};
    expect(address.toJson(), {'id': 'a1', ...fields});
    await api.putAddress(address);
    await api.putAddress(const SavedAddress(id: 'a1', label: 'Home', street: 'Main', latitude: 43.2));
    expect(bodies, [fields, {'label': 'Home', 'street': 'Main', 'apartment': ''}]);
  });

  test('HttpBackend speaks the documented wire format', () async {
    final seen = <String>[];
    Future<http.Response> send(http.BaseRequest Function() build) async {
      final r = build() as http.Request;
      seen.add('${r.method} ${r.url.path}');
      if (r.method == 'GET') {
        return http.Response(jsonEncode([{'id': 'a1', 'label': 'Дом', 'street': 'Абая 10', 'apartment': '5'}]), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      }
      if (r.method == 'PUT') {
        expect(jsonDecode(r.body), {'label': 'Дом', 'street': 'Абая 10', 'apartment': '5'});
        return r.url.path.endsWith('limit') ? http.Response(jsonEncode({'code': 'address_limit'}), 422) : http.Response('{}', 201);
      }
      return http.Response('', 204);
    }

    final api = HttpBackend(baseUrl: 'https://x.test', send: send);
    expect((await api.listAddresses()).single.street, 'Абая 10');
    await api.putAddress(const SavedAddress(id: 'a1', label: 'Дом', street: 'Абая 10', apartment: '5'));
    await api.deleteAddress('a1');
    expect(seen, ['GET /api/v1/me/addresses', 'PUT /api/v1/me/addresses/a1', 'DELETE /api/v1/me/addresses/a1']);
    await expectLater(api.putAddress(const SavedAddress(id: 'limit', label: 'Дом', street: 'Абая 10', apartment: '5')), throwsA(isA<AddressLimitReached>()));
  });
}
