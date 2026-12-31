import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/app.dart' show businessLightTheme;
import 'package:zangar_business/beauty/alerts/beauty_push.dart';
import 'package:zangar_business/beauty/beauty_shell.dart';
import 'package:zangar_business/beauty/beauty_workspace.dart';
import 'package:zangar_business/beauty/booking_screen.dart';
import 'package:zangar_business/beauty/media/beauty_media.dart';
import 'package:zangar_business/beauty/media/gallery_screen.dart';
import 'package:zangar_business/beauty/money/finance_screen.dart';
import 'package:zangar_business/beauty/money/money_model.dart';
import 'package:zangar_business/beauty/specialist_schedule_screen.dart';
import 'package:zangar_business/shell/app_settings.dart';
import 'package:zangar_business/ui/service_photos.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_push/zangar_push.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

import 'beauty_fake.dart';
import 'package:zangar_business/beauty/beauty_kit.dart' show money;

Future<void> _pump(WidgetTester t, Widget home) async {
  t.view.physicalSize = const Size(800, 1900);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    theme: businessLightTheme(),
    locale: const Locale('ru'),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: home,
  ));
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

Widget _shell(FakeBeauty f, {ValueNotifier<String?>? opening}) =>
    BeautyShell(api: f.api, settings: AppSettings(), onSignOut: () {}, opening: opening);

class _Picker implements ServicePhotoPicker {
  _Picker(this.bytes);
  final List<int> bytes;
  @override
  Future<PickedServicePhoto?> pick() async => PickedServicePhoto(Uint8List.fromList(bytes), 'image/png');
}

class _Uploader implements ServicePhotoUploader {
  final puts = <String>[];
  @override
  Future<void> put(String url, Uint8List bytes, String contentType) async => puts.add('$url $contentType ${bytes.length}');
}

const _png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0];

class _Fixed implements MembershipProbe {
  @override
  Future<MembershipResult> check() async => const MembershipResult(Membership.member, name: 'Лаванда');
}

class _Memory implements WorkspaceStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

class _Transport implements PushTransport {
  int deleted = 0;
  @override
  Future<void> initialize() async {}
  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<String?> token() async => 'token-1';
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
  Future<void> deleteToken() async => deleted++;
}

class _Storage implements PushStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

void main() {
  testWidgets('the client name and masked phone show only when the server sends them', (t) async {
    final f = FakeBeauty();
    await _pump(t, BookingScreen(api: f.api, id: '1'));
    expect(find.textContaining('Клиент ·'), findsNothing);
    expect(find.textContaining('+7'), findsNothing);
    f.withClient = true;
    await _pump(t, BookingScreen(key: UniqueKey(), api: f.api, id: '1'));
    expect(find.text('Алия Т.'), findsOneWidget);
    expect(find.textContaining('+7 7** *** 12 34'), findsOneWidget);
    expect(find.text('Ход работы'), findsNothing, reason: 'a pending request has no progress yet');
  });

  testWidgets('a walk-in visit is sent with the chosen service, start, name and an idempotency key', (t) async {
    final f = FakeBeauty();
    await _pump(t, _shell(f));
    await _tap(t, 'beauty-tab-calendar');
    await _tap(t, 'add-visit');
    expect(t.widget<FilledButton>(find.byKey(const Key('visit-save'))).onPressed, isNull);
    await _tap(t, 'visit-service-s1');
    await _tap(t, 'slot-16:00');
    await t.enterText(find.byKey(const Key('visit-name')), 'Алия');
    await t.pumpAndSettle();
    await _tap(t, 'visit-save');
    final body = f.bodies['POST /partner/appointments'] as Map;
    expect(body['serviceIds'], ['s1']);
    expect(body['clientName'], 'Алия');
    expect(body['clientPhone'], isNull);
    expect(body['slotStart'], contains('T16:00'));
    expect(find.byKey(const Key('visit-save')), findsNothing);
  });

  testWidgets('a specialist keeps own breaks and hours; a conflict is explained', (t) async {
    final f = FakeBeauty();
    await _pump(t, SpecialistScheduleScreen(api: f.api, specialist: (await f.api.specialists()).first));
    await _tap(t, 'own-day-2');
    await _tap(t, 'add-break-2');
    f.refusals['PUT /partner/specialists/m1/schedule'] = (409, 'schedule_conflicts_bookings');
    await _tap(t, 'master-schedule-save');
    expect(find.textContaining('сначала перенесите'), findsOneWidget);
    final body = f.bodies['PUT /partner/specialists/m1/schedule'] as Map;
    expect(body['days'], [{'weekday': 2, 'startTime': '10:00', 'endTime': '19:00'}]);
    expect(body['breaks'], hasLength(2));
  });

  testWidgets('finance shows the server totals and works without the report', (t) async {
    final f = FakeBeauty();
    await _pump(t, FinanceScreen(api: f.api));
    expect(find.text('Не оплачено'), findsOneWidget);
    f.refusals['GET /partner/reports/finance'] = (404, 'not_found');
    await _pump(t, FinanceScreen(key: UniqueKey(), api: f.api));
    expect(find.byKey(const Key('paid-total')), findsOneWidget);
    expect(find.text('Не оплачено'), findsNothing);
  });

  testWidgets('a salon-typed contact is marked as not verified', (t) async {
    final f = FakeBeauty()..withClient = true;
    await _pump(t, BookingScreen(api: f.api, id: '1'));
    expect(find.byKey(const Key('client-unverified')), findsNothing);
    f.contactSource = 'salon';
    await _pump(t, BookingScreen(key: UniqueKey(), api: f.api, id: '1'));
    expect(find.byKey(const Key('client-unverified')), findsOneWidget);
  });

  testWidgets('bookings: search, status chips and the master filter', (t) async {
    final f = FakeBeauty();
    await _pump(t, _shell(f));
    await _tap(t, 'beauty-tab-bookings');
    await _tap(t, 'pill-3'); // completed
    expect(find.byKey(const Key('booking-4')), findsOneWidget);
    expect(find.byKey(const Key('booking-1')), findsNothing);
    await _tap(t, 'pill-0');
    await t.enterText(find.byKey(const Key('history-search')), 'маникюр');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('booking-2')), findsOneWidget);
    expect(find.byKey(const Key('booking-1')), findsNothing);
    await t.enterText(find.byKey(const Key('history-search')), '');
    await _tap(t, 'calendar-filters');
    await _tap(t, 'filter-status-confirmed');
    await _tap(t, 'filter-apply');
    expect(find.byKey(const Key('booking-2')), findsOneWidget);
    expect(find.byKey(const Key('booking-3')), findsNothing);
  });

  testWidgets('calendar: the day, its views and blocking time', (t) async {
    final f = FakeBeauty();
    await _pump(t, _shell(f));
    await _tap(t, 'beauty-tab-calendar');
    expect(f.log, contains(matches(r'GET /partner/appointments\?from=\d{4}-\d\d-\d\d&to=\d{4}-\d\d-\d\d&page=0&size=200')));
    final today = DateUtils.dateOnly(CityTime.now());
    final tomorrow = DateUtils.addDaysToDate(today, 1);
    if (tomorrow.weekday != 1) {
      await _tap(t, 'week-day-${tomorrow.weekday - 1}');
      expect(find.byKey(const Key('agenda-1')), findsOneWidget);
      expect(find.byKey(const Key('block-1')), findsOneWidget);
      expect(find.byKey(const Key('column-m1')), findsOneWidget);
    } else {
      await _tap(t, 'calendar-next');
    }
    await _tap(t, 'view-week');
    expect(find.byKey(const Key('week-row-1')), findsOneWidget);
    await _tap(t, 'view-month');
    expect(find.byKey(Key('month-${today.month}-${today.day}')), findsOneWidget);
    await _tap(t, 'block-time');
    await _tap(t, 'save-time-off');
    expect(f.log.where((l) => l.startsWith('POST /partner/specialists/m1/time-off')), hasLength(1));
  });

  test('money counts only confirmed payments of the period', () async {
    final f = FakeBeauty()..paymentStatus = 'succeeded';
    final all = (await f.api.appointmentList()).items;
    final now = CityTime.now();
    final wide = DateTimeRange(start: DateUtils.addDaysToDate(DateUtils.dateOnly(now), -3), end: DateUtils.addDaysToDate(now, 3));
    final stats = MoneyStats(all, wide);
    expect((stats.paid, stats.paidCount, stats.average, stats.toCheck), (12000, 1, 12000, 0));
    expect(stats.byMethod, {'transfer': 12000});
    expect(stats.total, 4);
    expect(MoneyStats(all, periodRange(Period.today, now)).paid, 0);
    f.paymentStatus = 'processing';
    final checking = MoneyStats((await f.api.appointmentList()).items, wide);
    expect((checking.paid, checking.toCheck), (0, 12000));
    expect(periodRange(Period.quarter, DateTime(2026, 12, 29)).start, DateTime(2026, 10, 1));
    expect(periodRange(Period.quarter, DateTime(2026, 12, 29)).end, DateTime(2026, 12, 31));
  });

  testWidgets('finance opens from the profile with the server totals', (t) async {
    final f = FakeBeauty()..paymentStatus = 'succeeded';
    await _pump(t, _shell(f));
    await _tap(t, 'beauty-tab-more');
    await _tap(t, 'more-finance');
    await _tap(t, 'segment-2');
    expect(find.byKey(const Key('paid-total')), findsOneWidget);
    await _tap(t, 'segment-3');
    await _tap(t, 'period-apply');
    expect(find.byKey(const Key('paid-total')), findsOneWidget);
  });

  testWidgets('the salon creates a promo code and switches it off', (t) async {
    final f = FakeBeauty();
    await _pump(t, _shell(f));
    await _tap(t, 'beauty-tab-more');
    await _tap(t, 'more-promos');
    await _tap(t, 'add-promo');
    await t.enterText(find.byKey(const Key('promo-code')), 'SPRING');
    await _tap(t, 'promo-percent');
    await t.enterText(find.byKey(const Key('promo-value')), '10');
    await t.pumpAndSettle();
    await _tap(t, 'promo-save');
    final sent = f.bodies['POST /partner/promo-codes'] as Map;
    expect([sent['code'], sent['kind'], sent['value'], sent['audienceRule']], ['SPRING', 'percent', 10, 'any']);
    expect(sent.containsKey('funding'), isFalse);
    expect(find.text('SPRING · −10%'), findsOneWidget);
    await _tap(t, 'stop-SPRING');
    await t.tap(find.text('Отключить').last);
    await t.pumpAndSettle();
    expect(f.log, contains('POST /partner/promo-codes/pc-SPRING/deactivate'));
    expect(find.text('Отключён'), findsOneWidget);
  });

  testWidgets('a discounted visit shows what the client has to pay', (t) async {
    final opening = ValueNotifier<String?>(null);
    await _pump(t, _shell(FakeBeauty()..discount = 2000, opening: opening));
    opening.value = '4';
    await t.pumpAndSettle();
    expect(find.byKey(const Key('booking-discount')), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const Key('booking-payable'))).data, money(10000));
  });

  testWidgets('switched off promo codes are listed but not created', (t) async {
    final f = FakeBeauty()..promoEnabled = false;
    await _pump(t, _shell(f));
    await _tap(t, 'beauty-tab-more');
    await _tap(t, 'more-promos');
    expect(find.byKey(const Key('add-promo')), findsNothing);
  });

  testWidgets('the bell counts unread events; reading them all clears it; a tapped push opens its booking', (t) async {
    final f = FakeBeauty();
    final opening = ValueNotifier<String?>(null);
    await _pump(t, _shell(f, opening: opening));
    expect(t.widget<Badge>(find.byKey(const Key('bell-badge'))).isLabelVisible, isTrue);
    await _tap(t, 'bell');
    expect(find.byKey(const Key('notification-2')), findsOneWidget);
    await _tap(t, 'read-all');
    expect(f.log, contains('POST /partner/notifications/read'));
    await _tap(t, 'biz-back');
    expect(t.widget<Badge>(find.byKey(const Key('bell-badge'))).isLabelVisible, isFalse);
    opening.value = '2';
    await t.pumpAndSettle();
    expect(find.byType(BookingScreen), findsOneWidget);
    expect(opening.value, isNull);
  });

  testWidgets('a gallery photo is prepared, uploaded and confirmed; a wrong file is refused', (t) async {
    final f = FakeBeauty();
    final uploader = _Uploader();
    final service = (await f.api.services()).first;
    await _pump(t, GalleryScreen(api: f.api, service: service, media: BeautyMedia(picker: _Picker(_png), uploader: uploader)));
    await _tap(t, 'add-photo');
    expect(uploader.puts, ['http://upload.test/put image/png 12']);
    expect(f.bodies['POST /partner/services/s1/gallery/confirm'], {'contentType': 'image/png', 'sizeBytes': 12, 'revision': 'r1'});
    await _tap(t, 'remove-photo-g1');
    await _tap(t, 'beauty-dialog-ok');
    expect(f.log, contains('DELETE /partner/services/s1/gallery/g1'));

    await _pump(t, GalleryScreen(key: UniqueKey(), api: f.api, service: service, media: BeautyMedia(picker: _Picker([1, 2, 3]), uploader: uploader)));
    await _tap(t, 'add-photo');
    expect(uploader.puts, hasLength(1));
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('the salon logo and a specialist photo go to their own endpoints', (t) async {
    final f = FakeBeauty();
    final media = BeautyMedia(picker: _Picker(_png), uploader: _Uploader());
    await _pump(t, BeautyShell(api: f.api, settings: AppSettings(), onSignOut: () {}, media: media));
    await _tap(t, 'beauty-tab-more');
    await _tap(t, 'more-salon');
    await _tap(t, 'replace-logo');
    expect(f.log, containsAll(['POST /partner/logo', 'POST /partner/logo/confirm']));
    await _tap(t, 'biz-back');
    await _tap(t, 'beauty-tab-team');
    await _tap(t, 'specialist-m1');
    await _tap(t, 'master-photo');
    expect(f.log, containsAll(['POST /partner/specialists/m1/photo', 'POST /partner/specialists/m1/photo/confirm']));
  });

  testWidgets('the domain control switches between Home Services and Beauty in both directions', (t) async {
    final controller = WorkspaceController(store: _Memory(), modules: [
      WorkspaceModule(domain: WorkspaceDomain.homeServices, probe: _Fixed(), builder: (_) => const Scaffold(body: WorkspaceSegments())),
      WorkspaceModule(domain: WorkspaceDomain.beauty, probe: _Fixed(), builder: (_) => _shell(FakeBeauty())),
    ]);
    addTearDown(controller.dispose);
    await _pump(t, WorkspaceHost(controller: controller, onSignOut: () {}));
    expect(find.byType(BeautyShell), findsNothing);
    await _tap(t, 'domain-beauty');
    expect(find.byType(BeautyShell), findsOneWidget);
    await _tap(t, 'domain-home_services');
    expect(find.byType(BeautyShell), findsNothing);
  });

  test('Beauty push registers with Beauty only and leaves the token to the primary client', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final sent = <String>[];
    PushApi api(String base) => PushApi(
        baseUrl: base,
        send: (build) async {
          final request = build() as http.Request;
          sent.add('${request.method} ${request.url.host}${request.url.path}');
          return MockClient((_) async => http.Response('{}', 200)).send(request).then(http.Response.fromStream);
        });
    final transport = _Transport();
    final primary = PushService(app: PushApp.business, transport: transport, api: api('http://hs'), storage: _Storage(), locale: () => 'ru');
    final beauty = beautyPushService(primary: primary, transport: transport, api: api('http://beauty'), storage: _Storage(), locale: () => 'ru');
    await beauty.start();
    expect(PushService.active, same(primary), reason: 'screens keep talking to the primary client');
    await beauty.signedIn();
    expect(sent, contains('PUT beauty/api/v1/notifications/devices'));
    expect(sent.where((l) => l.startsWith('PUT hs/')), isEmpty);
    await beauty.beforeSignOut();
    expect(sent, contains('DELETE beauty/api/v1/notifications/devices'));
    expect(transport.deleted, 0);

    final workspace = BeautyWorkspace(api: FakeBeauty().api, probe: _Fixed(), homeServicesProbe: _Fixed(), store: _Memory(), push: beauty);
    expect(workspace.claim(const PushMessage(eventId: 'e', action: 'create', bookingId: 'x')), isFalse);
    expect(workspace.claim(const PushMessage(eventId: 'beauty:1', action: 'create', domain: 'beauty', targetId: 'a1')), isTrue);
    expect(workspace.opening.value, 'a1');
  });
}
