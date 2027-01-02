import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/http_backend.dart';
import 'package:zangar_client/shell/edit_profile_screen.dart';
import 'package:zangar_client/shell/user_profile.dart';

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;

class FakeProfileServer implements ProfileApi {
  String? name;
  String? surname;
  bool offline = false;

  @override
  Future<ProfileName> getName() async {
    if (offline) throw Exception('offline');
    return (displayName: name, surname: surname);
  }

  @override
  Future<ProfileName> putName(String displayName, String? newSurname) async {
    if (offline) throw Exception('offline');
    name = displayName;
    if (newSurname != null && newSurname.isNotEmpty) surname = newSurname;
    return (displayName: name, surname: surname);
  }
}

void main() {
  test('the name comes from the server, is validated and changes only after the server accepted it', () async {
    final server = FakeProfileServer()..name = 'Айгерим';
    final p = UserProfile(remote: server);
    expect(p.displayName, isNull);
    await p.load();
    expect(p.displayName, 'Айгерим');
    expect(await p.save('   '), isFalse);
    expect(await p.save('x' * 61), isFalse);
    expect(await p.save('  Данияр  '), isTrue);
    expect(p.displayName, 'Данияр');
    expect(await p.save('Данияр', surname: '  Сериков '), isTrue);
    expect(p.surname, 'Сериков');
    expect(p.fullName, 'Данияр Сериков');
    expect(await p.save('Данияр', surname: 'y' * 61), isFalse); // surname validated like the name
    expect(p.surname, 'Сериков');
    server.offline = true;
    expect(await p.save('Другое'), isFalse);
    expect(p.displayName, 'Данияр');
    await p.load();
    expect(p.loadFailed, isTrue);
    p.clear();
    expect(p.displayName, isNull);
  });

  test('sign-out invalidates pending reads and permits the next account to load immediately', () async {
    final server = FakeProfileServer()..name = 'Previous';
    final profile = UserProfile(remote: server);
    final first = profile.load();
    profile.clear();
    expect(profile.loading, isFalse);
    final names = <String?>[];
    profile.addListener(() => names.add(profile.displayName));
    server.name = 'Current';
    await profile.load();
    await first;
    expect(names, isNot(contains('Previous')));
    expect(profile.displayName, 'Current');
  });

  test('a late save cannot repopulate a signed-out profile', () async {
    final profile = UserProfile(remote: FakeProfileServer());
    final pending = profile.save('Previous');
    profile.clear();
    expect(await pending, isFalse);
    expect(profile.displayName, isNull);
    expect(profile.needsCompletion, isFalse);
  });

  test('HttpBackend speaks the documented wire format', () async {
    final seen = <String>[];
    Future<http.Response> send(http.BaseRequest Function() build) async {
      final r = build() as http.Request;
      seen.add('${r.method} ${r.url.path}');
      if (r.method == 'PUT') {
        expect(jsonDecode(r.body), {'displayName': 'Данияр', 'surname': 'Сериков'});
        return http.Response(jsonEncode({'displayName': 'Данияр', 'surname': 'Сериков'}), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      }
      return http.Response(jsonEncode({'displayName': null, 'surname': null}), 200);
    }

    final api = HttpBackend(baseUrl: 'https://x.test', send: send);
    expect(await api.getName(), (displayName: null, surname: null));
    expect(await api.putName('Данияр', 'Сериков'), (displayName: 'Данияр', surname: 'Сериков'));
    expect(seen, ['GET /api/v1/me/profile', 'PUT /api/v1/me/profile']);
  });

  testWidgets('a profile that failed to load is asked again and fills the open form', (t) async {
    final server = FakeProfileServer()
      ..name = 'Айгерим'
      ..offline = true;
    final profile = UserProfile(remote: server);
    await signedIn(t, FakeBackend(services: [electrician]), openServices: false, profile: profile);
    expect(profile.loadFailed, isTrue);
    server.offline = false;
    await t.tap(find.byKey(const Key('tab-profile')));
    await pause(t);
    final navigator = t.state<NavigatorState>(find.byType(Navigator).first);
    unawaited(navigator.push(MaterialPageRoute<void>(builder: (context) => EditProfileScreen(profile: profile))));
    await pause(t);
    expect(find.widgetWithText(TextField, 'Айгерим'), findsOneWidget);
  });
}
