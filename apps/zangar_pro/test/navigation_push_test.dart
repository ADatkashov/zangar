import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart' show Feed, FeedItem;
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/auth/pro_auth.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_push/zangar_push.dart';

import 'support/fake_jobs.dart' show FakeApi, job;

/// Push / deep-link navigation: the notification feed (and the job it names) opens ABOVE the tab the
/// person was on, Back returns to that same tab, a second tap never stacks a duplicate feed, a tap that
/// arrives signed out waits for sign-in, and session expiry removes every pushed screen.
class _Browser implements AuthBrowser {
  @override
  Future<Uri?> authorize(Uri url, String scheme) async => null;
}

class _Auth extends ProAuth {
  _Auth(IdentitySession s, this._p) : super(session: s);
  ProAuthPhase _p;
  @override
  ProAuthPhase get phase => _p;
  void set(ProAuthPhase p) {
    _p = p;
    notifyListeners();
  }
}

class _Transport implements PushTransport {
  @override
  Future<void> initialize() async {}
  @override
  Future<bool> hasPermission() async => false;
  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<String?> token() async => null;
  @override
  Stream<String> get tokenRefreshes => const Stream.empty();
  @override
  Stream<PushMessage> get foreground => const Stream.empty();
  @override
  Stream<PushMessage> get opened => const Stream.empty();
  @override
  Future<PushMessage?> launchMessage() async => null;
  @override
  Future<void> showForeground(PushMessage message) async {}
  @override
  Future<void> deleteToken() async {}
}

const _tap = PushMessage(eventId: 'e1', action: 'assign', bookingId: 'o1');

class _Rig {
  final api = FakeApi([job(JobStatus.assigned, id: 'o1')])
    ..feedData = Feed(
      unread: 1,
      items: [FeedItem(id: 1, bookingId: 'o1', serviceTitle: 'Электрик', action: 'assign', status: 'pending', at: DateTime(2026, 12, 8, 10), read: false)],
    );
  late final _Auth auth;
  late final PushService push;
  int exits = 0;

  Future<void> boot(WidgetTester t, ProAuthPhase phase) async {
    t.view.physicalSize = const Size(800, 1600);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'SystemNavigator.pop') exits++;
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final session = IdentitySession(
      config: IdentityConfig.forApp(IdentityApp.pro, issuer: 'https://idp.test/realms/zangar-dev'),
      store: InMemoryStore(),
      browser: _Browser(),
    );
    auth = _Auth(session, phase);
    push = PushService(
      app: PushApp.pro,
      transport: _Transport(),
      api: PushApi(baseUrl: 'https://api.test', send: (_) async => throw UnimplementedError()),
      storage: MemoryPushStorage(),
      locale: () => 'ru',
      enabled: false,
    );
    await t.pumpWidget(ProApp(auth: auth, api: api, push: push));
    await t.pumpAndSettle();
  }

  Future<void> back(WidgetTester t) async {
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
  }
}

void main() {
  testWidgets('push tap opens the feed and its job above the current tab; Back returns to that tab', (t) async {
    final r = _Rig();
    await r.boot(t, ProAuthPhase.signedIn);
    await t.tap(find.byKey(const Key('tab-profile')));
    await t.pumpAndSettle();
    r.push.onOpen!(_tap);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('job-back')), findsOneWidget, reason: 'the job named by the push is opened above the feed');
    await r.back(t);
    expect(find.byKey(const Key('notifications')), findsOneWidget, reason: 'job -> feed');
    await r.back(t);
    expect(find.byKey(const Key('profile')), findsOneWidget, reason: 'feed -> the tab the person was on');
    expect(r.exits, 0);
    await r.back(t); // Profile -> Home (shell rule), still no exit
    expect(find.byKey(const Key('tab-body-home')).evaluate().isNotEmpty || find.byKey(const Key('tab-body-home-1')).evaluate().isNotEmpty, true);
    expect(r.exits, 0);
  });

  testWidgets('a push naming a job opens it even while the feed is already open', (t) async {
    final r = _Rig();
    await r.boot(t, ProAuthPhase.signedIn);
    r.push.onOpen!(const PushMessage(eventId: 'e1', action: 'assign'));
    await t.pumpAndSettle();
    r.push.onOpen!(_tap);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('job-back')), findsOneWidget);
    await r.back(t);
    await r.back(t);
    expect(find.byKey(const Key('notifications')), findsNothing, reason: 'still a single feed');
  });

  testWidgets('the same job push again, with its job open, stacks nothing', (t) async {
    final r = _Rig();
    await r.boot(t, ProAuthPhase.signedIn);
    r.push.onOpen!(_tap);
    await t.pumpAndSettle();
    r.push.onOpen!(_tap);
    await t.pumpAndSettle();
    await r.back(t);
    await r.back(t);
    expect(find.byKey(const Key('tab-home')), findsOneWidget);
    expect(find.byKey(const Key('notifications')), findsNothing);
    expect(r.exits, 0);
  });

  testWidgets('a second tap while the feed is open does not stack a duplicate', (t) async {
    final r = _Rig();
    await r.boot(t, ProAuthPhase.signedIn);
    r.push.onOpen!(const PushMessage(eventId: 'e1', action: 'assign'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('notifications')), findsOneWidget);
    r.push.onOpen!(const PushMessage(eventId: 'e2', action: 'assign'));
    await t.pumpAndSettle();
    await r.back(t);
    expect(find.byKey(const Key('notifications')), findsNothing, reason: 'one Back closes the single feed');
    expect(find.byKey(const Key('tab-home')), findsOneWidget);
    expect(r.exits, 0);
  });

  testWidgets('a tap while signed out waits and opens once after sign-in; expiry pops every pushed screen', (t) async {
    final r = _Rig();
    await r.boot(t, ProAuthPhase.signedOut);
    r.push.onOpen!(const PushMessage(eventId: 'e1', action: 'assign'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('notifications')), findsNothing, reason: 'nothing opens above the sign-in page');
    r.auth.set(ProAuthPhase.signedIn);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('notifications')), findsOneWidget);
    r.auth.set(ProAuthPhase.sessionExpired);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('notifications')), findsNothing, reason: 'expiry removes pushed screens');
    expect(find.byKey(const Key('tab-home')), findsNothing, reason: 'no shell above sign-in');
  });
}
