import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_push/zangar_push.dart';

class FakeTransport implements PushTransport {
  bool permission = true;
  String? tokenValue = 'tok-aaaaaaaaaaaaaaaaaaaaaaaa';
  final refresh = StreamController<String>.broadcast();
  final fg = StreamController<PushMessage>.broadcast();
  final op = StreamController<PushMessage>.broadcast();
  PushMessage? launch;
  Future<String?>? tokenGate;
  final shown = <PushMessage>[];
  int deleted = 0;
  int inits = 0;
  @override
  Future<void> initialize() async => inits++;
  @override
  Future<bool> hasPermission() async => permission;
  int prompts = 0;
  Completer<bool>? promptResult;
  @override
  Future<bool> requestPermission() async {
    prompts++;
    return promptResult?.future ?? Future.value(permission);
  }
  @override
  Future<String?> token() async => tokenGate ?? tokenValue;
  @override
  Stream<String> get tokenRefreshes => refresh.stream;
  @override
  Stream<PushMessage> get foreground => fg.stream;
  @override
  Stream<PushMessage> get opened => op.stream;
  @override
  Future<PushMessage?> launchMessage() async => launch;
  @override
  Future<void> showForeground(PushMessage m) async => shown.add(m);
  @override
  Future<void> deleteToken() async => deleted++;
}

class Calls {
  final requests = <http.BaseRequest>[];
  final bodies = <Map<String, dynamic>>[];
  final statuses = <int>[]; // queued responses; empty = 204
  bool offline = false;
}

PushApi apiFor(Calls c) => PushApi(
      baseUrl: 'https://api.test',
      send: (build) async {
        final r = build();
        c.requests.add(r);
        if (r is http.Request && r.body.isNotEmpty) c.bodies.add(jsonDecode(r.body) as Map<String, dynamic>);
        if (c.offline) throw http.ClientException('offline');
        final status = c.statuses.isEmpty ? 204 : c.statuses.removeAt(0);
        return http.Response('{"pushEnabled":true,"hideDetails":false}', status == 204 && r.method == 'PUT' && r.url.path.endsWith('/preferences') ? 200 : status);
      },
    );

PushMessage msg(String id, {String action = 'assign'}) => PushMessage(eventId: id, action: action, bookingId: 'b1', app: 'client');

void main() {
  late FakeTransport t;
  late Calls calls;
  late MemoryPushStorage storage;
  late List<PushMessage> opened;
  late List<PushMessage> foreground;
  late PushService s;

  setUp(() {
    t = FakeTransport();
    calls = Calls();
    storage = MemoryPushStorage();
    opened = [];
    foreground = [];
    s = PushService(app: PushApp.client, transport: t, api: apiFor(calls), storage: storage, locale: () => 'kk', onOpen: opened.add, onForeground: foreground.add, afterFrame: () async {});
  });

  test('registers the device after sign-in with the app, a stable installation id, locale and token', () async {
    await s.start();
    expect(s.status, PushStatus.idle);
    expect(calls.requests, isEmpty, reason: 'nothing is sent before sign-in');
    await s.signedIn();
    expect(s.status, PushStatus.registered);
    final b = calls.bodies.single;
    expect(b['app'], 'client');
    expect(b['platform'], 'android');
    expect(b['locale'], 'kk');
    expect(b['token'], 'tok-aaaaaaaaaaaaaaaaaaaaaaaa');
    expect(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch(b['installationId'] as String), isTrue);
    final first = b['installationId'];
    await s.beforeSignOut();
    await s.signedIn();
    expect(calls.bodies.last['installationId'], first, reason: 'the installation id survives sign-out');
  });

  test('an iOS device registers as ios', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await s.start();
    await s.signedIn();
    expect(calls.bodies.single['platform'], 'ios');
  });

  test('a token that is not available yet stays pending and registers on resume', () async {
    t.tokenValue = null;
    await s.start();
    await s.signedIn();
    expect(s.status, PushStatus.pending);
    expect(calls.requests, isEmpty);
    t.tokenValue = 'tok-cccccccccccccccccccccccc';
    await s.resume();
    expect(s.status, PushStatus.registered);
  });

  test('restore, refresh and resume never prompt; settings can request and retry', () async {
    t.permission = false;
    await s.start();
    await s.signedIn();
    t.refresh.add('rotated');
    await Future<void>.delayed(Duration.zero);
    await s.resume();
    expect(t.prompts, 0);
    expect(calls.requests, isEmpty);
    await s.enableOnDevice();
    expect(s.status, PushStatus.permissionDenied);
    expect(t.prompts, 1);
    t.permission = true;
    await s.enableOnDevice();
    expect(t.prompts, 2);
    expect(s.status, PushStatus.registered);
    expect(calls.requests, hasLength(1));
    t.permission = false;
    await s.resume();
    expect(s.status, PushStatus.permissionDenied);
    t.permission = true;
    await s.resume();
    expect(s.status, PushStatus.registered);
    expect(t.prompts, 2);
  });

  test('sign-out while the permission sheet is open discards a late grant', () async {
    t.permission = false;
    await s.start();
    await s.signedIn();
    t.promptResult = Completer<bool>();
    final pending = s.enableOnDevice();
    await s.enableOnDevice();
    expect(t.prompts, 1);
    await s.beforeSignOut();
    final count = calls.requests.length;
    t.promptResult!.complete(true);
    await pending;
    expect(s.status, PushStatus.idle);
    expect(calls.requests, hasLength(count));
  });

  test('a refused permission registers nothing', () async {
    t.permission = false;
    await s.start();
    await s.signedIn();
    expect(s.status, PushStatus.permissionDenied);
    expect(calls.requests, isEmpty);
  });

  test('offline registration stays pending and is retried on resume', () async {
    calls.offline = true;
    await s.start();
    await s.signedIn();
    expect(s.status, PushStatus.pending);
    calls.offline = false;
    await s.resume();
    expect(s.status, PushStatus.registered);
  });

  test('a token refresh registers the new token; the same token is not sent twice', () async {
    await s.start();
    await s.signedIn();
    t.refresh.add('tok-bbbbbbbbbbbbbbbbbbbbbbbb');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(calls.bodies.last['token'], 'tok-bbbbbbbbbbbbbbbbbbbbbbbb');
    final n = calls.bodies.length;
    await s.resume();
    expect(calls.bodies.length, n);
  });

  test('403 from the backend is forbidden, not retried by resume; 409 is retried once', () async {
    calls.statuses.add(403);
    await s.start();
    await s.signedIn();
    expect(s.status, PushStatus.forbidden);
    await s.resume();
    expect(calls.bodies.length, 1);

    calls.statuses.addAll([409, 204]);
    await s.signedIn();
    expect(s.status, PushStatus.registered);
    expect(calls.bodies.length, 3);
  });

  test('a foreground message is shown and synced once per event id', () async {
    await s.start();
    await s.signedIn();
    t.fg..add(msg('e1'))..add(msg('e1'))..add(msg('e2'));
    await Future<void>.delayed(Duration.zero);
    expect(t.shown.map((m) => m.eventId), ['e1', 'e2']);
    expect(foreground.length, 2);
  });

  test('a suppressed foreground message shows no system notification but is still synced', () async {
    await s.start();
    await s.signedIn();
    s.suppressForeground = (m) => m.action == 'order_message' && m.bookingId == 'b1';
    t.fg.add(msg('m1', action: 'order_message'));
    t.fg.add(msg('m2', action: 'assign'));
    await Future<void>.delayed(Duration.zero);
    expect(t.shown.map((m) => m.eventId), ['m2']);
    expect(foreground.map((m) => m.eventId), ['m1', 'm2']);
    s.suppressForeground = null;
    t.fg.add(msg('m3', action: 'order_message'));
    await Future<void>.delayed(Duration.zero);
    expect(t.shown.map((m) => m.eventId), ['m2', 'm3']);
  });

  test('foreground messages are dropped while nobody is signed in', () async {
    await s.start();
    t.fg.add(msg('e1'));
    await Future<void>.delayed(Duration.zero);
    expect(t.shown, isEmpty);
  });

  test('a tap is routed once; a cold-start tap waits for the restored session', () async {
    t.launch = msg('cold');
    await s.start();
    expect(opened, isEmpty, reason: 'session not restored yet');
    await s.signedIn();
    expect(opened.map((m) => m.eventId), ['cold']);
    t.op..add(msg('cold'))..add(msg('e9'))..add(msg('e9'));
    await Future<void>.delayed(Duration.zero);
    expect(opened.map((m) => m.eventId), ['cold', 'e9']);
  });

  test('a cold-start tap opens without waiting for the device registration', () async {
    t.launch = msg('cold');
    final gate = Completer<String?>();
    t.tokenGate = gate.future;
    await s.start();
    final signingIn = s.signedIn();
    await pumpEventQueue();
    expect(opened.map((m) => m.eventId), ['cold']);
    gate.complete('tok');
    await signingIn;
  });

  test('a kept tap waits for the signed-in screens and is dropped by a sign-out in between', () async {
    final frames = <Completer<void>>[];
    final waiting = PushService(app: PushApp.client, transport: t, api: apiFor(calls), storage: storage, locale: () => 'kk', onOpen: opened.add, afterFrame: () {
      final frame = Completer<void>();
      frames.add(frame);
      return frame.future;
    });
    t.launch = msg('cold');
    await waiting.start();
    await waiting.signedIn();
    expect(opened, isEmpty);
    frames.single.complete();
    await pumpEventQueue();
    expect(opened.map((m) => m.eventId), ['cold']);
    await waiting.beforeSignOut();
    t.op.add(msg('again'));
    await pumpEventQueue();
    await waiting.signedIn();
    await waiting.beforeSignOut();
    frames.last.complete();
    await pumpEventQueue();
    expect(opened.map((m) => m.eventId), ['cold']);
  });

  test('a local notification payload gives back its target, and nothing else does', () {
    final m = messageFromPayload(jsonEncode(msg('e1').toData()));
    expect([m?.eventId, m?.action, m?.bookingId], ['e1', 'assign', 'b1']);
    expect(messageFromPayload(null), isNull);
    expect(messageFromPayload('not json'), isNull);
    expect(messageFromPayload('[1]'), isNull);
  });

  test('a cold-start tap is discarded if the user signs out before the session returns', () async {
    t.launch = msg('cold');
    await s.start();
    await s.beforeSignOut();
    await s.signedIn();
    expect(opened, isEmpty);
  });

  test('sign-out revokes on the backend and deletes the token even when the revoke fails', () async {
    await s.start();
    await s.signedIn();
    calls.offline = true;
    await s.beforeSignOut();
    expect(t.deleted, 1);
    expect(s.status, PushStatus.idle);
    final del = calls.requests.last;
    expect(del.method, 'DELETE');
    expect(del.url.queryParameters['app'], 'client');
    t.fg.add(msg('late'));
    await Future<void>.delayed(Duration.zero);
    expect(t.shown, isEmpty, reason: 'nothing is shown to the previous user after sign-out');
  });

  test('disabled build never touches Firebase', () async {
    final off = PushService(app: PushApp.pro, transport: t, api: apiFor(calls), storage: storage, locale: () => 'ru', enabled: false);
    await off.start();
    await off.signedIn();
    expect(off.status, PushStatus.disabled);
    expect(t.inits, 0);
    expect(calls.requests, isEmpty);
  });

  test('a failing Firebase initialization leaves push disabled and never throws into the app', () async {
    final broken = _Broken();
    final b = PushService(app: PushApp.client, transport: broken, api: apiFor(calls), storage: storage, locale: () => 'ru');
    await b.start();
    await b.signedIn();
    await b.beforeSignOut();
    expect(b.status, PushStatus.disabled);
    expect(calls.requests, isEmpty);
  });

  test('payload parsing needs an event id and an action; text never leaks into the routed data', () {
    expect(PushMessage.fromData({'action': 'assign'}), isNull);
    expect(PushMessage.fromData({'eventId': '1'}), isNull);
    final m = PushMessage.fromData({'eventId': '7', 'action': 'create', 'bookingId': 'b', 'app': 'business'}, title: 'ZANGAR', body: 'Новый заказ')!;
    expect(m.toData().containsKey('body'), isFalse);
    expect(m.toData()['bookingId'], 'b');
  });

  test('the server-chosen channel is kept for the foreground notification but is not routed data', () {
    final m = PushMessage.fromData({'eventId': '7', 'action': 'create'}, channel: pushChannelReminders)!;
    expect(m.channel, pushChannelReminders);
    expect(m.toData().containsKey('channel'), isFalse);
    expect(pushChannelIds, containsAll([pushChannelOrders, pushChannelReminders, pushChannelSupport]));
  });

  test('hideDetails is sent alone, so it never changes the push on/off preference', () async {
    await s.start();
    await s.signedIn();
    calls.bodies.clear();
    await s.setHideDetails(true);
    expect(calls.bodies.single, {'hideDetails': true});
  });

  test('a request that never answers fails instead of blocking later registrations', () async {
    final api = PushApi(baseUrl: 'https://api.test', send: (_) => Completer<http.Response>().future, timeout: const Duration(milliseconds: 20));
    await expectLater(api.revoke(app: PushApp.client, installationId: 'i'), throwsA(isA<TimeoutException>()));
  });
}

class _Broken extends FakeTransport {
  @override
  Future<void> initialize() async => throw StateError('no firebase');
}
