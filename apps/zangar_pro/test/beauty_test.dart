import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/auth/pro_auth.dart';
import 'package:zangar_pro/beauty/push.dart';
import 'package:zangar_pro/beauty/shell.dart';
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/beauty/workspaces.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/shell/pro_shell.dart';
import 'package:zangar_pro/ui/pro_kit.dart' show ProKit;
import 'package:zangar_push/zangar_push.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

import 'support/fake_beauty.dart';
import 'support/fake_jobs.dart' show FakeApi, job;

class _Browser implements AuthBrowser {
  @override
  Future<Uri?> authorize(Uri url, String scheme) async => null;
}

class _Auth extends ProAuth {
  _Auth(IdentitySession s) : super(session: s);
  ProAuthPhase _p = ProAuthPhase.signedIn;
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

typedef _Rig = ({_Auth auth, PushService push});

/// The waiting-for-link screen is where a code is offered.
const _unlinked = JobsApiException(403, 'not_a_specialist');

Future<_Rig> _boot(WidgetTester t, BeautyWorkspace? beauty, {bool settle = true, Object? meError}) async {
  t.view.physicalSize = const Size(780, 1700);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  final auth = _Auth(
    IdentitySession(
      config: IdentityConfig.forApp(IdentityApp.pro, issuer: 'https://idp.test/realms/zangar-dev'),
      store: InMemoryStore(),
      browser: _Browser(),
    ),
  );
  final push = PushService(
    app: PushApp.pro,
    transport: _Transport(),
    api: PushApi(baseUrl: 'https://api.test', send: (_) async => throw UnimplementedError()),
    storage: MemoryPushStorage(),
    locale: () => 'ru',
    enabled: false,
  );
  await t.pumpWidget(
    ProApp(
      auth: auth,
      api: FakeApi([job(JobStatus.assigned, id: 'o1')])..meError = meError,
      push: push,
      beauty: beauty,
    ),
  );
  settle ? await t.pumpAndSettle() : await t.pump();
  return (auth: auth, push: push);
}

Future<void> _confirmDecline(WidgetTester t) async {
  await t.tap(find.descendant(of: find.byType(ZV31Dialog), matching: find.byType(FilledButton)));
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, String key) async {
  final finder = find.byKey(Key(key));
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

void main() {
  group('workspaces', () {
    testWidgets('a Home Services specialist sees the same shell, with no switch and no Beauty screens', (t) async {
      final fake = FakeBeauty();
      await _boot(t, fake.workspace(homeServices: Membership.member, beauty: Membership.notMember));
      expect(find.byType(ProShell), findsOneWidget);
      expect(find.byKey(const Key('tab-orders')), findsOneWidget);
      expect(find.byKey(const Key('domain-switch')), findsNothing);
      expect(fake.log, isEmpty);
    });

    testWidgets('the Home Services shell is there at once while Beauty has not answered, and is not rebuilt', (
      t,
    ) async {
      final slow = Completer<void>();
      await _boot(t, FakeBeauty().workspace(homeServices: Membership.member, beautyGate: slow.future), settle: false);
      expect(find.byKey(const Key('tab-orders')), findsOneWidget);
      final before = t.state(find.byType(ProShell));
      slow.complete();
      await t.pumpAndSettle();
      expect(t.state(find.byType(ProShell)), same(before));
    });

    testWidgets('a Beauty-only specialist gets the Beauty workspace and no switch', (t) async {
      final slow = Completer<void>();
      await _boot(t, FakeBeauty().workspace(beautyGate: slow.future), settle: false);
      await t.pump();
      expect(find.byKey(const Key('splash')), findsOneWidget);
      slow.complete();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('beauty-body-home')), findsOneWidget);
      expect(find.byType(ProShell), findsNothing);
      expect(find.byKey(const Key('domain-switch')), findsNothing);
    });

    testWidgets('with both domains the Today chip and the segmented control switch and back', (t) async {
      await _boot(t, FakeBeauty().workspace(homeServices: Membership.member));
      expect(find.byType(ProShell), findsOneWidget);
      // «Сегодня» has the V3.1 chip, not the full-width control.
      expect(find.byKey(const Key('domain-beauty')), findsNothing);
      await _tap(t, 'domain-switch');
      await _tap(t, 'domain-beauty');
      expect(find.byKey(const Key('beauty-body-home')), findsOneWidget);
      // Beauty «Сегодня» has the same chip; its other tabs the segmented control.
      await _tap(t, 'domain-switch');
      await _tap(t, 'domain-homeServices');
      expect(find.byType(ProShell), findsOneWidget);
      // The other Home Services tabs draw no switch, as their V3.1 frames do.
      await _tap(t, 'tab-orders');
      expect(find.byKey(const Key('domain-switch')), findsNothing);
    });

    testWidgets('a failed «Сегодня» still offers the other domain', (t) async {
      await _boot(t, FakeBeauty().workspace(homeServices: Membership.member), meError: StateError('down'));
      expect(find.byKey(const Key('dashboard-error')), findsOneWidget);
      await _tap(t, 'domain-switch');
      await _tap(t, 'domain-beauty');
      expect(find.byKey(const Key('beauty-body-home')), findsOneWidget);
    });

    testWidgets('a specialist without a company link can join a salon by its code', (t) async {
      final fake = FakeBeauty();
      final beauty = fake.workspace(homeServices: Membership.member, beauty: Membership.notMember);
      await _boot(t, beauty, meError: _unlinked);
      await _tap(t, 'beauty-invite-open');
      await t.enterText(find.byKey(const Key('invite-code')), 'ABCD-1234');
      (beauty.probe as FakeProbe).result = const MembershipResult(Membership.member, name: 'Студия «Лаванда»');
      await _tap(t, 'invite-send');
      expect(fake.log, contains('POST /api/v1/pro/invite/accept'));
      expect(find.byKey(const Key('invite-done')), findsOneWidget);
    });

    testWidgets('the Beauty profile offers a salon code, as its frame does', (t) async {
      await _boot(t, FakeBeauty().workspace());
      await _tap(t, 'beauty-tab-profile');
      await _tap(t, 'beauty-profile-invite');
      expect(find.byKey(const Key('invite-code')), findsOneWidget);
    });

    testWidgets('a wrong invitation code is told on the field', (t) async {
      final fake = FakeBeauty()..refusals['POST /api/v1/pro/invite/accept'] = (404, 'invite_invalid');
      await _boot(t, fake.workspace(homeServices: Membership.member, beauty: Membership.notMember), meError: _unlinked);
      await _tap(t, 'beauty-invite-open');
      await t.enterText(find.byKey(const Key('invite-code')), 'WRONG');
      await _tap(t, 'invite-send');
      expect(find.text('Код не подошёл'), findsOneWidget);
      expect(find.text('Проверьте его или попросите салон выдать новый.'), findsOneWidget);
    });

    testWidgets('a build without Beauty is the Home Services app', (t) async {
      await _boot(t, null);
      expect(find.byType(ProShell), findsOneWidget);
      expect(find.byKey(const Key('domain-switch')), findsNothing);
    });

    test('the probe reads /pro/me: member by company name, not_a_specialist, else unknown', () async {
      Future<MembershipResult> answer(int status, Object body) => ProMeProbe(
        url: Uri.parse('http://b/api/v1/pro/me'),
        send: (_) async => http.Response.bytes(utf8.encode(jsonEncode(body)), status),
      ).check();
      final member = await answer(200, {'name': 'Асель', 'partnerName': 'Лаванда'});
      expect((member.membership, member.name), (Membership.member, 'Лаванда'));
      expect((await answer(403, {'code': 'not_a_specialist'})).membership, Membership.notMember);
      expect((await answer(403, {'code': 'forbidden'})).membership, Membership.unknown);
      expect((await answer(503, {'code': 'x'})).membership, Membership.unknown);
    });
  });

  group('Beauty screens', () {
    testWidgets('today: availability, figures from the visits, what follows, and the unread bell', (t) async {
      final fake = FakeBeauty();
      await _boot(t, fake.workspace());
      expect(find.text('На линии'), findsOneWidget);
      expect(find.text(ProKit.money(7000)), findsWidgets); // the one paid visit of today
      expect(find.byKey(const Key('visit-1')), findsOneWidget); // the earliest visit still open
      expect(find.byKey(const Key('upcoming-2')), findsOneWidget);
      expect(find.byKey(const Key('upcoming-1')), findsNothing);
      expect(find.byKey(const Key('visit-3')), findsNothing);
      expect(t.widget<ZV31IconButton>(find.byKey(const Key('beauty-bell'))).badge, isTrue);
      await _tap(t, 'beauty-availability');
      expect(fake.log, contains('PUT /api/v1/pro/availability'));
      expect(fake.available, isFalse);
      expect(find.text('Не на линии'), findsOneWidget);
    });

    testWidgets('today: the new visit is accepted, then started and completed from the bottom zone', (t) async {
      final fake = FakeBeauty();
      await _boot(t, fake.workspace());
      await _tap(t, 'today-accept');
      expect(fake.log, contains('POST /api/v1/pro/appointments/1/accept?expectedVersion=3'));
      await _tap(t, 'slide-alternative');
      await t.tap(find.descendant(of: find.byType(ZV31Dialog), matching: find.byType(FilledButton)));
      await t.pumpAndSettle();
      expect(fake.statuses['1'], 'in_progress');
      await t.drag(find.byKey(const Key('slide-thumb')), const Offset(600, 0));
      await t.pumpAndSettle();
      expect(fake.statuses['1'], 'completed');
      expect(find.byKey(const Key('visit-2')), findsOneWidget); // the next one takes the card
    });

    testWidgets('today: a new visit can be declined after asking', (t) async {
      final fake = FakeBeauty();
      await _boot(t, fake.workspace());
      await _tap(t, 'today-decline');
      await _confirmDecline(t);
      expect(fake.statuses['1'], 'confirmed');
      expect(find.text('Запись возвращена салону'), findsOneWidget);
      expect(find.byKey(const Key('visit-2')), findsOneWidget);
    });

    testWidgets('today: a moved visit says its new time', (t) async {
      final fake = FakeBeauty()..action = 'reschedule';
      await _boot(t, fake.workspace());
      expect(find.byKey(const Key('visit-moved')), findsOneWidget);
      await _tap(t, 'today-accept');
      expect(find.byKey(const Key('visit-moved')), findsNothing);
    });

    testWidgets('a closed visit says why and offers nothing', (t) async {
      final fake = FakeBeauty();
      fake.statuses['1'] = 'no_show';
      await _boot(t, fake.workspace());
      await _tap(t, 'beauty-tab-bookings');
      await _tap(t, 'visit-1');
      expect(find.text('Запись закрыта'), findsOneWidget);
      expect(find.text('Салон отметил, что клиент не пришёл.'), findsOneWidget);
      for (final key in ['act-accept', 'act-start', 'act-complete', 'act-decline', 'client']) {
        expect(find.byKey(Key(key)), findsNothing);
      }
    });

    testWidgets('accept, start and complete a visit, with the expected version', (t) async {
      final fake = FakeBeauty();
      await _boot(t, fake.workspace());
      await _tap(t, 'visit-1');
      expect(find.byKey(const Key('client')), findsNothing); // the server sent no client
      await _tap(t, 'act-accept');
      expect(fake.log, contains('POST /api/v1/pro/appointments/1/accept?expectedVersion=3'));
      await _tap(t, 'act-start');
      await _tap(t, 'slide-alternative');
      await t.tap(find.descendant(of: find.byType(ZV31Dialog), matching: find.byType(FilledButton)));
      await t.pumpAndSettle();
      expect(fake.statuses['1'], 'completed');
      expect(find.byKey(const Key('act-complete')), findsNothing);
    });

    testWidgets('the visit buttons stay off until the new state is read', (t) async {
      final fake = FakeBeauty();
      await _boot(t, fake.workspace());
      await _tap(t, 'visit-1');
      final gate = Completer<void>();
      fake.readGate = gate.future;
      await t.tap(find.byKey(const Key('act-accept')));
      await t.pump();
      await t.pump();
      await t.tap(find.byKey(const Key('act-accept')), warnIfMissed: false);
      gate.complete();
      await t.pumpAndSettle();
      expect(fake.log.where((l) => l.startsWith('POST /api/v1/pro/appointments/1/accept')).length, 1);
      expect(find.byKey(const Key('act-start')), findsOneWidget);
    });

    testWidgets('a refresh that overtakes the reload keeps the buttons off until it lands', (t) async {
      final fake = FakeBeauty();
      final workspace = fake.workspace();
      await _boot(t, workspace);
      await _tap(t, 'visit-1');
      final first = Completer<void>(), second = Completer<void>();
      fake.readGate = first.future;
      await t.tap(find.byKey(const Key('act-accept')));
      await t.pump();
      await t.pump();
      fake.readGate = second.future;
      workspace.changes.bump();
      first.complete();
      await t.pump();
      await t.pump();
      await t.tap(find.byKey(const Key('act-accept')), warnIfMissed: false);
      second.complete();
      await t.pumpAndSettle();
      expect(fake.log.where((l) => l.startsWith('POST /api/v1/pro/appointments/1/accept')).length, 1);
    });

    testWidgets('a deactivated specialist is told why and can sign out', (t) async {
      final fake = FakeBeauty()..refusals['GET /api/v1/pro/me'] = (403, 'specialist_deactivated');
      var signedOut = false;
      await t.pumpWidget(
        MaterialApp(
          home: BeautyProShell(beauty: fake.workspace(), settings: AppSettings(), onSignOut: () => signedOut = true),
        ),
      );
      await t.pumpAndSettle();
      await _tap(t, 'beauty-blocked-sign-out');
      expect(signedOut, false, reason: 'asked to confirm first');
      await _tap(t, 'logout-confirm');
      expect(signedOut, true);
    });

    testWidgets('no connection on a tab with two requests reads as offline', (t) async {
      final fake = FakeBeauty()..offline = true;
      await t.pumpWidget(
        MaterialApp(home: BeautyProShell(beauty: fake.workspace(), settings: AppSettings(), onSignOut: () {})),
      );
      await t.pumpAndSettle();
      expect(find.byType(ZOfflineState), findsOneWidget);
    });

    testWidgets('a visit that cannot load still has its way back', (t) async {
      final fake = FakeBeauty()..refusals['GET /api/v1/pro/appointments/1'] = (500, 'internal');
      await _boot(t, fake.workspace());
      await _tap(t, 'visit-1');
      expect(find.byKey(const Key('beauty-back')), findsOneWidget);
    });

    testWidgets('a salon promo code shows what the client pays', (t) async {
      final fake = FakeBeauty()..discount = 1000;
      await _boot(t, fake.workspace());
      expect(find.text(ProKit.money(6000)), findsWidgets); // 7 000 less the discount
      await _tap(t, 'visit-1');
      expect(find.byKey(const Key('visit-discount')), findsOneWidget);
    });

    testWidgets('decline asks first and returns the visit to the salon', (t) async {
      final fake = FakeBeauty();
      await _boot(t, fake.workspace());
      await _tap(t, 'visit-1');
      await _tap(t, 'act-decline');
      await _confirmDecline(t);
      expect(fake.statuses['1'], 'confirmed');
      expect(find.text('Запись возвращена салону'), findsOneWidget);
      expect(find.byKey(const Key('beauty-body-home')), findsOneWidget);
    });

    testWidgets('a stale visit is told and read again', (t) async {
      final fake = FakeBeauty()..refusals['POST /api/v1/pro/appointments/1/accept'] = (409, 'stale_version');
      await _boot(t, fake.workspace());
      await _tap(t, 'visit-1');
      final reads = fake.log.where((l) => l == 'GET /api/v1/pro/appointments/1').length;
      await _tap(t, 'act-accept');
      expect(find.text('Запись уже изменилась. Мы обновили данные.'), findsOneWidget);
      expect(fake.log.where((l) => l == 'GET /api/v1/pro/appointments/1').length, reads + 1);
    });

    testWidgets('the client name is drawn when the server sends them', (t) async {
      final fake = FakeBeauty(withClient: true);
      await _boot(t, fake.workspace());
      await _tap(t, 'visit-1');
      expect(find.byKey(const Key('client')), findsOneWidget);
      expect(find.text('Айгерим С.'), findsOneWidget);
      // The frames draw the name alone: no phone, masked or not.
      expect(find.textContaining('12 34'), findsNothing);
      fake.api.forgetClients();
      expect(fake.api.clientOf('1'), isNull);
    });

    testWidgets('bookings: rows with day and status, status chips and search', (t) async {
      await _boot(t, FakeBeauty().workspace());
      await _tap(t, 'beauty-tab-bookings');
      expect(find.text('12:00 · Окрашивание волос'), findsOneWidget);
      expect(find.text('Сегодня · Ожидает подтверждения'), findsOneWidget);
      expect(find.text('Вчера · Клиент не пришёл'), findsOneWidget);
      expect(find.byKey(const Key('visit-4')), findsOneWidget);
      await _tap(t, 'filterDone');
      expect(find.byKey(const Key('visit-3')), findsOneWidget);
      expect(find.byKey(const Key('visit-1')), findsNothing);
      await _tap(t, 'filterAll');
      await t.enterText(find.byKey(const Key('beauty-search')), 'стрижка');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('visit-2')), findsOneWidget);
      expect(find.byKey(const Key('visit-1')), findsNothing);
      await t.enterText(find.byKey(const Key('beauty-search')), 'zzz');
      await t.pumpAndSettle();
      expect(find.text('Ничего не найдено'), findsOneWidget);
    });

    testWidgets('calendar: the day, another week, then the week that opens a day', (t) async {
      await _boot(t, FakeBeauty().workspace());
      await _tap(t, 'beauty-tab-calendar');
      expect(find.byKey(const Key('block-1')), findsOneWidget);
      expect(find.text('Назначена · 90 мин'), findsNothing);
      expect(find.text('Ожидает подтверждения · 90 мин'), findsOneWidget);
      expect(find.text('График ведёт салон в ZANGAR Business.'), findsOneWidget);
      await _tap(t, 'day-next-week');
      expect(find.text('Записей нет'), findsOneWidget);
      await _tap(t, 'calendar-week');
      expect(find.textContaining('запис'), findsNothing); // an empty week has no counts
      expect(find.text('Выходной'), findsOneWidget); // the salon is closed on Sunday
      await _tap(t, 'calendar-day');
      await _tap(t, 'day-prev-week');
      await _tap(t, 'calendar-week');
      final today = CityTime.now().weekday;
      expect(
        find.descendant(of: find.byKey(Key('week-day-$today')), matching: find.text('3 записи')),
        findsOneWidget,
      );
      await _tap(t, 'week-day-$today');
      expect(find.byKey(const Key('block-2')), findsOneWidget);
    });

    testWidgets('the calendar week words time off, full or partial', (t) async {
      final now = CityTime.now();
      final sunday = DateTime(now.year, now.month, now.day + (7 - now.weekday));
      final monday = DateTime(sunday.year, sunday.month, sunday.day + 1);
      final tuesday = DateTime(sunday.year, sunday.month, sunday.day + 2);
      String wire(DateTime d, int hour) => CityTime.toWire(DateTime(d.year, d.month, d.day, hour));
      final fake = FakeBeauty()
        ..timeOff = [
          {'id': 'o1', 'specialistId': 'm1', 'startsAt': wire(monday, 0), 'endsAt': wire(monday, 23)},
          {'id': 'o2', 'specialistId': 'm1', 'startsAt': wire(tuesday, 13), 'endsAt': wire(tuesday, 15)},
        ];
      await _boot(t, fake.workspace());
      await _tap(t, 'beauty-tab-calendar');
      await _tap(t, 'day-next-week');
      await _tap(t, 'calendar-week');
      expect(find.text('Отсутствие'), findsOneWidget);
      expect(find.text('Отсутствие 13:00–15:00'), findsOneWidget);
    });

    testWidgets('income counts only paid visits and says whose money it is', (t) async {
      await _boot(t, FakeBeauty().workspace());
      await _tap(t, 'beauty-tab-income');
      expect(t.widget<Text>(find.byKey(const Key('income-total'))).data, ProKit.money(7000));
      await t.scrollUntilVisible(find.byKey(const Key('operation-3')), 200);
      expect(find.textContaining('не ваше вознаграждение'), findsOneWidget);
      // Only the paid visit is an operation, and a row opens it.
      expect(find.byKey(const Key('operation-1')), findsNothing);
      await _tap(t, 'operation-3');
      expect(find.text('Запись №BT-2043'), findsOneWidget);
    });

    testWidgets('profile: rating of published reviews, reviews, salon hours, settings', (t) async {
      await _boot(t, FakeBeauty().workspace());
      await _tap(t, 'beauty-tab-profile');
      expect(find.text('★ 4,5 · 2 отзыва'), findsOneWidget);
      await _tap(t, 'beauty-reviews');
      expect(find.byKey(const Key('rating-average')), findsOneWidget);
      await t.scrollUntilVisible(find.textContaining('Не опубликован'), 200);
      expect(find.text('★ 5 · Маникюр с покрытием'), findsOneWidget);
      expect(find.textContaining('Без комментария'), findsOneWidget);
      await _tap(t, 'beauty-back');
      await _tap(t, 'beauty-schedule');
      expect(find.text('Выходной'), findsOneWidget);
      expect(find.text('10:00–19:00'), findsNWidgets(6));
      expect(find.text('Ваш график ведёт салон.'), findsOneWidget);
      await t.tap(find.byType(ZV31IconButton));
      await t.pumpAndSettle();
      await _tap(t, 'beauty-settings');
      expect(find.byKey(const Key('beauty-sign-out')), findsOneWidget);
    });

    testWidgets('notifications: read all, and a row opens its visit', (t) async {
      final fake = FakeBeauty();
      await _boot(t, fake.workspace());
      await _tap(t, 'beauty-bell');
      expect(find.text('Новая запись'), findsOneWidget);
      expect(find.textContaining('Сегодня 12:00'), findsOneWidget); // the new visit's time, from the visits
      await _tap(t, 'read-all');
      expect(fake.log, contains('POST /api/v1/pro/notifications/read'));
      expect(find.byKey(const Key('read-all')), findsNothing);
      await _tap(t, 'notice-2');
      expect(find.text('Запись №BT-2041'), findsOneWidget);
    });

    test('the appointment list reads every page and starts two months back', () async {
      final fake = FakeBeauty()..pageSize = 1;
      final visits = await fake.api.appointments();
      expect(visits.map((v) => v.id), ['4', '3', '1', '2']);
      final asked = fake.log.where((l) => l.startsWith('GET /api/v1/pro/appointments')).toList();
      expect(asked, hasLength(4));
      expect(asked.first, contains('from='));
      expect(asked.last, contains('page=3'));
    });

    testWidgets('the schedule shows own hours, breaks and the time off of the next seven days', (t) async {
      final now = CityTime.now();
      // The next Monday, today included: the only working day of these own hours.
      final monday = DateTime(now.year, now.month, now.day + (1 - now.weekday) % 7);
      String wire(int hour) => CityTime.toWire(DateTime(monday.year, monday.month, monday.day, hour));
      final fake = FakeBeauty()
        ..ownDays = [
          {'weekday': 1, 'startTime': '11:00:00', 'endTime': '15:00:00'},
        ]
        ..ownBreaks = [
          {'weekday': 1, 'startTime': '13:00', 'endTime': '13:30'},
        ]
        ..timeOff = [
          {'id': 'o1', 'specialistId': 'm1', 'startsAt': wire(11), 'endsAt': wire(12), 'reason': 'Отпуск'},
        ];
      await _boot(t, fake.workspace());
      await _tap(t, 'beauty-tab-profile');
      await _tap(t, 'beauty-schedule');
      expect(find.text('11:00–15:00 · перерыв 13:00–13:30 · отсутствие 11:00–12:00'), findsOneWidget);
      expect(find.text('Выходной'), findsNWidgets(6));
      expect(fake.log.where((l) => l.startsWith('GET /api/v1/public/salons')), isEmpty);
      fake.timeOff = [
        {'id': 'o2', 'specialistId': 'm1', 'startsAt': wire(0), 'endsAt': wire(23)},
      ];
      await t.tap(find.byType(ZV31IconButton));
      await t.pumpAndSettle();
      await _tap(t, 'beauty-schedule');
      expect(find.text('Отсутствие'), findsOneWidget);
    });

    testWidgets('a start before the visit time is refused in words', (t) async {
      final fake = FakeBeauty()..refusals['POST /api/v1/pro/appointments/2/start'] = (409, 'too_early');
      await _boot(t, fake.workspace());
      await _tap(t, 'beauty-tab-bookings');
      await _tap(t, 'visit-2');
      await _tap(t, 'act-start');
      expect(find.text('Ещё рано: время визита не наступило'), findsOneWidget);
    });

    test('a switched-off direction is not a membership to wait for', () async {
      final probe = ProMeProbe(
        url: Uri.parse('http://beauty/api/v1/pro/me'),
        send: (_) async => http.Response('{"code":"feature_disabled"}', 403),
      );
      expect((await probe.check()).membership, Membership.notMember);
    });

    testWidgets('no connection offers a retry that loads', (t) async {
      final fake = FakeBeauty()..offline = true;
      await _boot(t, fake.workspace());
      expect(find.text('Повторить'), findsOneWidget);
      fake.offline = false;
      await t.tap(find.text('Повторить'));
      await t.pumpAndSettle();
      expect(find.text('На линии'), findsOneWidget);
    });

    testWidgets('a Beauty push opens its visit; expiry removes it', (t) async {
      final fake = FakeBeauty();
      final rig = await _boot(t, fake.workspace());
      final nav = t.state<NavigatorState>(find.byType(Navigator).first);
      nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('half-written form'))));
      await t.pumpAndSettle();
      rig.push.onOpen!(const PushMessage(eventId: 'beauty:1', action: 'assign', domain: 'beauty', targetId: '1'));
      await t.pumpAndSettle();
      expect(find.text('Запись №BT-2041'), findsOneWidget);
      nav.pop(); // the visit opened above the form, which is still there
      await t.pumpAndSettle();
      expect(find.text('half-written form'), findsOneWidget);
      // A push for the visit already on screen reads it again.
      final reads = fake.log.where((l) => l.startsWith('GET') && l.endsWith('/appointments/1')).length;
      rig.push.onOpen!(const PushMessage(eventId: 'beauty:1b', action: 'move', domain: 'beauty', targetId: '1'));
      await t.pumpAndSettle();
      expect(fake.log.where((l) => l.startsWith('GET') && l.endsWith('/appointments/1')).length, greaterThan(reads));
      for (final event in ['beauty:2', 'beauty:3']) {
        rig.push.onOpen!(PushMessage(eventId: event, action: 'assign', domain: 'beauty', targetId: '1'));
        await t.pumpAndSettle();
      }
      nav.pop(); // one screen for one visit, however many pushes name it
      await t.pumpAndSettle();
      expect(find.text('Запись №BT-2041'), findsNothing);
      rig.push.onOpen!(const PushMessage(eventId: 'beauty:4', action: 'assign', domain: 'beauty', targetId: '1'));
      await t.pumpAndSettle();
      rig.auth.set(ProAuthPhase.sessionExpired);
      await t.pumpAndSettle();
      expect(find.text('Запись №BT-2041'), findsNothing);
    });
  });

  group('push: one device, two backends', () {
    (ProPushApi, List<String>) rig({
      required int home,
      required int beauty,
      bool member = true,
      Future<void>? beautyGate,
    }) {
      final log = <String>[];
      PushApi api(String name, int status, [Future<void>? gate]) => PushApi(
        baseUrl: 'http://$name',
        send: (build) async {
          final r = build();
          await gate;
          log.add('$name ${r.method}');
          // Reading the preference answers 200 where writing answers 204.
          return http.Response(
            '{"pushEnabled":${name == 'beauty'}}',
            r.method == 'GET' && status == 204 ? 200 : status,
          );
        },
      );
      final b = api('beauty', beauty, beautyGate);
      final home0 = api('home', home);
      return (ProPushApi(baseUrl: home0.baseUrl, send: home0.send, beauty: b, hasBeauty: () => member), log);
    }

    Future<void> register(PushApi api) => api.register(app: PushApp.pro, installationId: 'i', token: 't', locale: 'ru');

    test('a Home Services specialist never waits for Beauty', () async {
      final (api, log) = rig(home: 204, beauty: 403, member: false, beautyGate: Completer<void>().future);
      await register(api);
      await api.revoke(app: PushApp.pro, installationId: 'i');
      expect(log, ['home PUT', 'home DELETE']);
    });

    test('a Beauty-only specialist is registered by Beauty when Home Services refuses', () async {
      final (api, _) = rig(home: 403, beauty: 204);
      await register(api);
      expect((await api.preferences(PushApp.pro)).push, isTrue);
    });

    test('a Beauty outage is retried until Beauty registers, and never after sign-out', () async {
      for (final signOut in [false, true]) {
        var answers = 0;
        final b = PushApi(baseUrl: 'http://beauty', send: (build) async {
          if (build().method != 'PUT') return http.Response('', 204);
          return http.Response('', ++answers < 3 ? 503 : 204);
        });
        final home = rig(home: 204, beauty: 204).$1;
        final api = ProPushApi(baseUrl: 'http://home', send: home.send, beauty: b, retryDelays: const [Duration.zero, Duration.zero, Duration.zero]);
        await register(api);
        if (signOut) await api.revoke(app: PushApp.pro, installationId: 'i');
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(answers, signOut ? 1 : 3);
      }
    });

    test('both refusing, or Home Services failing, is a failure', () async {
      await expectLater(register(rig(home: 403, beauty: 403).$1), throwsA(isA<PushApiException>()));
      await expectLater(register(rig(home: 500, beauty: 204).$1), throwsA(isA<PushApiException>()));
    });
  });
}
