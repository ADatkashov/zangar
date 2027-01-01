import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart' show Feed;
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/auth/pro_auth.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/location/location_sharing.dart';

import 'support/fake_jobs.dart';
import 'support/fake_realtime.dart';
import 'support/fake_sharing.dart';

class _Browser implements AuthBrowser {
  @override
  Future<Uri?> authorize(Uri url, String scheme) async => null;
}

class _App {
  _App(this.auth, this.sockets, this.sharing, this.location);
  final ProAuth auth;
  final List<FakeSocket> sockets;
  final LocationSharing sharing;
  final FakeLocationApi location;
}

Future<_App> _boot(WidgetTester t, FakeApi api) async {
  t.view.physicalSize = const Size(800, 2400);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  final auth = ProAuth(
    session: IdentitySession(
      config: IdentityConfig.forApp(IdentityApp.pro, issuer: 'https://idp.test/realms/zangar-dev'),
      store: InMemoryStore(),
      browser: _Browser(),
    ),
  );
  final (client, sockets) = fakeRealtime();
  addTearDown(client.dispose);
  final location = FakeLocationApi();
  final sharing = LocationSharing(api: location, source: FakePositions(), jobs: api.list, realtime: client);
  addTearDown(sharing.dispose);
  await t.pumpWidget(ProApp(auth: auth, api: api, realtime: client, sharing: sharing));
  expect(sockets, isEmpty, reason: 'no connection before sign-in');
  await auth.completeNative();
  await t.pumpAndSettle();
  sockets.single.ready();
  await _signalled(t);
  return _App(auth, sockets, sharing, location);
}

Future<void> _signalled(WidgetTester t) async {
  await t.pump(const Duration(milliseconds: 400));
  await t.pumpAndSettle();
}

Future<void> _openJob(WidgetTester t) async {
  await t.tap(find.byKey(const Key('tab-orders')));
  await t.pumpAndSettle();
  await t.tap(find.text('Электрик').first);
  await t.pumpAndSettle();
}

Job _trip({int version = 1, JobStatus status = JobStatus.enRoute}) => job(status, version: version);

void main() {
  testWidgets('connects when signed in, refreshes the open list silently, disconnects on sign-out', (t) async {
    final api = FakeApi([job(JobStatus.accepted)]);
    final app = await _boot(t, api);
    await t.tap(find.byKey(const Key('tab-orders')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('jobs-search')), 'Элек');
    api.jobs = [job(JobStatus.accepted), job(JobStatus.assigned, id: 'j2', title: 'Электромонтаж')];
    app.sockets.single.signal('order', booking: 'j2');
    await _signalled(t);
    expect(find.text('Электромонтаж'), findsOneWidget);
    expect(find.text('Элек'), findsOneWidget, reason: 'typed text survives');

    await app.auth.signOut();
    await t.pumpAndSettle();
    expect(app.sockets.single.closed, isTrue);
  });

  testWidgets('the bell dot follows a notification signal', (t) async {
    final api = FakeApi([]);
    final app = await _boot(t, api);
    final dot = find.descendant(of: find.byType(AppBar), matching: find.byType(Positioned));
    expect(dot, findsNothing);
    api.feedData = const Feed(unread: 1, items: []);
    app.sockets.single.signal('notification');
    await _signalled(t);
    expect(dot, findsOneWidget);
    await app.auth.signOut();
    await t.pumpAndSettle();
  });

  testWidgets('sharing is an explicit choice, is shown everywhere and ends on sign-out', (t) async {
    final api = FakeApi([_trip()]);
    final app = await _boot(t, api);
    await _openJob(t);
    expect(find.textContaining('клиент, ваша компания и поддержка'), findsOneWidget);
    expect(app.location.log, isEmpty);
    expect(find.byKey(const Key('location-sharing-bar')), findsNothing);

    await t.tap(find.byKey(const Key('location-sharing-start')));
    await t.pumpAndSettle();
    expect(app.location.log, ['put:j1']);
    expect(find.byKey(const Key('location-sharing-bar')), findsOneWidget);
    await t.tap(find.byKey(const Key('job-back')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('location-sharing-bar')), findsOneWidget, reason: 'still on after leaving the job');

    await app.auth.signOut();
    await t.pumpAndSettle();
    expect(app.sharing.jobId, isNull);
    expect(find.byKey(const Key('location-sharing-bar')), findsNothing);
    final sent = app.location.log.length;
    await t.pump(const Duration(minutes: 1));
    expect(app.location.log.length, sent);
  });

  testWidgets('the bar switches sharing off', (t) async {
    final app = await _boot(t, FakeApi([_trip()]));
    await _openJob(t);
    await t.tap(find.byKey(const Key('location-sharing-start')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('location-sharing-bar-stop')));
    await t.pumpAndSettle();
    expect(app.location.log, ['put:j1', 'delete:j1']);
    expect(find.byKey(const Key('location-sharing-start')), findsOneWidget);
    await app.auth.signOut();
    await t.pumpAndSettle();
  });

  testWidgets('an open job follows a cancellation from elsewhere and stops sharing', (t) async {
    final api = FakeApi([_trip()]);
    final app = await _boot(t, api);
    await _openJob(t);
    await t.tap(find.byKey(const Key('location-sharing-start')));
    await t.pumpAndSettle();
    api.jobs = [_trip(version: 2, status: JobStatus.cancelled)];
    app.sockets.single.signal('order', booking: 'j1');
    await _signalled(t);
    expect(find.byKey(const Key('location-sharing')), findsNothing);
    expect(app.sharing.jobId, isNull);
    expect(app.location.log, ['put:j1', 'delete:j1']);
    await app.auth.signOut();
    await t.pumpAndSettle();
  });

  testWidgets('an order given to another specialist closes itself', (t) async {
    final api = FakeApi([job(JobStatus.accepted)]);
    final app = await _boot(t, api);
    await _openJob(t);
    api.jobs = [];
    app.sockets.single.signal('order', booking: 'j1');
    await _signalled(t);
    expect(find.byKey(const Key('job-back')), findsNothing);
    expect(find.text('Заказ больше не назначен вам'), findsOneWidget); // the snack bar
    await app.auth.signOut();
    await t.pumpAndSettle();
  });

  testWidgets('under a form the lost order is announced on return, the typed text stays meanwhile', (t) async {
    final api = FakeApi([job(JobStatus.arrived)]);
    final app = await _boot(t, api);
    await _openJob(t);
    await t.tap(find.byKey(const Key('job-problem-report')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('problem-comment')), 'не открывают дверь');
    api.jobs = [];
    app.sockets.single.signal('order', booking: 'j1');
    await _signalled(t);
    expect(find.text('не открывают дверь'), findsOneWidget);
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('job-gone')), findsOneWidget);
    await app.auth.signOut();
    await t.pumpAndSettle();
  });

  testWidgets('a chat signal adds the new message and leaves the draft alone', (t) async {
    final api = FakeApi([])
      ..supportData.add(
        SupportReq(id: 's1', category: 'app', message: 'Вопрос по приложению', status: 'open', createdAt: DateTime(2026, 12, 8)),
      );
    final app = await _boot(t, api);
    await t.tap(find.byKey(const Key('tab-profile')));
    await t.pumpAndSettle();
    for (final key in ['profile-help', 'help-write-support']) {
      if (key == 'profile-help') {
        await t.scrollUntilVisible(find.byKey(Key(key)), 200, scrollable: find.byType(Scrollable).last);
        await t.ensureVisible(find.byKey(Key(key)));
        await t.pumpAndSettle();
      }
      await t.tap(find.byKey(Key(key)));
      await t.pumpAndSettle();
    }
    await t.tap(find.byKey(const Key('support-s1')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('thread-input')), 'мой черновик');
    api.supportMsgs['s1'] = [ThreadMsg(id: 'm1', authorRole: 'support', body: 'Здравствуйте!', createdAt: DateTime(2026, 12, 8))];
    app.sockets.single.signal('chat');
    await _signalled(t);
    expect(find.text('Здравствуйте!'), findsOneWidget);
    expect(find.text('мой черновик'), findsOneWidget);
    await app.auth.signOut();
    await t.pumpAndSettle();
  });
}
