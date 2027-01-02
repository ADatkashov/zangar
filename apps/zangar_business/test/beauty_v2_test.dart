import 'dart:convert';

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
import 'package:zangar_business/beauty/beauty_strings.dart';
import 'package:zangar_business/beauty/calendar/free_windows.dart';
import 'package:zangar_business/beauty/service_editor.dart';
import 'package:zangar_business/beauty/media/beauty_media.dart';
import 'package:zangar_business/beauty/media/gallery_screen.dart';
import 'package:zangar_business/beauty/money/finance_screen.dart';
import 'package:zangar_business/beauty/money/money_model.dart';
import 'package:zangar_business/beauty/specialist_schedule_screen.dart';
import 'package:zangar_business/shell/app_settings.dart';
import 'package:zangar_business/ui/service_photos.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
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

/// The day-strip key of the day [ahead] of today.
String _dayKey(int ahead) {
  final d = DateUtils.addDaysToDate(CityTime.now(), ahead);
  return 'day-${d.month}-${d.day}';
}

Future<void> _tapFreeWindow(WidgetTester t) async {
  final window = find.byWidgetPredicate((w) => '${w.key}'.startsWith("[<'free-m1")).first;
  await t.ensureVisible(window);
  await t.pumpAndSettle();
  await t.tap(window);
  await t.pumpAndSettle();
}

FilledButton _saveButton(WidgetTester t) => t.widget<FilledButton>(find.byKey(const Key('visit-save')));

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
    // Open seven days, so tomorrow always has a free window.
    final f = FakeBeauty()..weekdays = 7;
    await _pump(t, _shell(f));
    await _tap(t, 'beauty-tab-calendar');
    await _tap(t, _dayKey(1));
    expect(find.byKey(const Key('add-visit')), findsNothing, reason: 'the frame adds from a free window');
    await _tapFreeWindow(t);
    await _tap(t, 'free-add-visit');
    expect(_saveButton(t).onPressed, isNull);
    await _tap(t, 'visit-services');
    await _tap(t, 'visit-service-s1');
    await _tap(t, 'visit-services-done');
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
    // One link for every day: its sheet opens on the first day with own hours.
    await _tap(t, 'add-break');
    await _tap(t, 'sheet-add-break');
    await _tap(t, 'day-done');
    expect(find.text('10:00–19:00 · перерыв 13:00–14:00'), findsOneWidget);
    f.refusals['PUT /partner/specialists/m1/schedule'] = (409, 'schedule_conflicts_bookings');
    await _tap(t, 'master-schedule-save');
    expect(find.textContaining('сначала перенесите'), findsOneWidget);
    final body = f.bodies['PUT /partner/specialists/m1/schedule'] as Map;
    expect(body['days'], [{'weekday': 2, 'startTime': '10:00', 'endTime': '19:00'}]);
    expect(body['breaks'], hasLength(2));
  });

  testWidgets('a day row opens its hours and breaks, and a break can be removed', (t) async {
    final f = FakeBeauty();
    await _pump(t, SpecialistScheduleScreen(api: f.api, specialist: (await f.api.specialists()).first));
    await _tap(t, 'day-row-1');
    await _tap(t, 'remove-break-0');
    await _tap(t, 'day-done');
    await _tap(t, 'master-schedule-save');
    final body = f.bodies['PUT /partner/specialists/m1/schedule'] as Map;
    expect(body['breaks'], isEmpty);
    expect(body['days'], isEmpty);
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

  testWidgets('calendar: the day, its views and blocking time from a free window', (t) async {
    final f = FakeBeauty()..weekdays = 7;
    await _pump(t, _shell(f));
    await _tap(t, 'beauty-tab-calendar');
    expect(f.log, contains(matches(r'GET /partner/appointments\?from=\d{4}-\d\d-\d\d&to=\d{4}-\d\d-\d\d&page=0&size=200')));
    final tomorrow = DateUtils.addDaysToDate(DateUtils.dateOnly(CityTime.now()), 1);
    await _tap(t, _dayKey(1));
    expect(find.byKey(const Key('agenda-1')), findsOneWidget);
    expect(find.byKey(const Key('block-1')), findsOneWidget);
    expect(find.byKey(const Key('column-m1')), findsOneWidget);
    await _tapFreeWindow(t);
    await _tap(t, 'free-block');
    expect(find.byKey(const Key('time-off-master')), findsNothing, reason: 'the window already names the specialist');
    await _tap(t, 'save-time-off');
    expect(f.log.where((l) => l.startsWith('POST /partner/specialists/m1/time-off')), hasLength(1));

    await _tap(t, 'view-week');
    expect(find.byKey(Key('week-bar-${tomorrow.weekday}')), findsOneWidget);
    await _tap(t, 'week-bar-${tomorrow.weekday}');
    expect(find.byKey(const Key('agenda-1')), findsOneWidget, reason: 'a bar opens its day');
    await _tap(t, 'view-month');
    expect(find.byKey(Key('month-${tomorrow.month}-${tomorrow.day}')), findsOneWidget);
    await _tap(t, 'month-day');
    expect(find.byKey(const Key('day-strip')), findsOneWidget, reason: 'the heading of the chosen day opens it');
  });

  testWidgets('calendar: a day without free windows keeps adding and blocking; other periods stay reachable', (t) async {
    // No working days at all, so no free window exists.
    final f = FakeBeauty()..weekdays = 0;
    await _pump(t, _shell(f));
    await _tap(t, 'beauty-tab-calendar');
    await _tap(t, 'block-time');
    await _tap(t, 'time-off-master-m2');
    await _tap(t, 'save-time-off');
    expect(f.log.where((l) => l.startsWith('POST /partner/specialists/m2/time-off')), hasLength(1));
    await _tap(t, 'add-visit');
    expect(find.byKey(const Key('visit-save')), findsOneWidget);
    await _tap(t, 'biz-back');

    int reads() => f.log.where((l) => l.startsWith('GET /partner/appointments?')).length;
    await _tap(t, 'view-month');
    var before = reads();
    await t.fling(find.byKey(const Key('calendar-swipe')), const Offset(-200, 0), 1000);
    await t.pumpAndSettle();
    expect(reads(), before + 1, reason: 'a swipe loads the next month');
    before = reads();
    await _tap(t, 'view-week');
    await t.fling(find.byKey(const Key('calendar-swipe')), const Offset(200, 0), 1000);
    await t.pumpAndSettle();
    expect(reads(), greaterThan(before));
    await _tap(t, 'calendar-period');
    expect(find.byType(DatePickerDialog), findsOneWidget);
  });

  testWidgets('today says the specialist is free only when nothing is over the requested time', (t) async {
    final f = FakeBeauty()..weekdays = 7;
    await _pump(t, _shell(f));
    expect(find.byKey(const Key('waiting-free')), findsOneWidget);
    expect(find.text('Айгерим: это время свободно'), findsOneWidget);
    expect(find.byKey(const Key('booking-3')), findsNothing, reason: 'one request card, the earliest');

    // A day off, a refused source and a specialist who takes no visits each leave the card silent.
    for (final silent in [
      FakeBeauty()..weekdays = 0,
      FakeBeauty()
        ..weekdays = 7
        ..refusals['GET /partner/specialists/m1/time-off'] = (500, 'boom'),
    ]) {
      await t.pumpWidget(const SizedBox());
      await _pump(t, _shell(silent));
      expect(find.byKey(const Key('booking-1')), findsOneWidget);
      expect(find.byKey(const Key('waiting-free')), findsNothing);
    }
  });

  test('a specialist is not free over a break, an absence or another booking with its buffer', () async {
    final f = FakeBeauty()..weekdays = 7;
    final all = (await f.api.appointmentList()).items;
    final request = all.first;
    final salon = await f.api.schedule();
    const none = SpecialistSchedule([], []);
    bool free({SpecialistSchedule own = none, List<TimeOff> away = const [], List<Appointment>? visits}) =>
        isFreeFor(visit: request, salonHours: salon, own: own, visits: visits ?? all, away: away);
    String hhmm(DateTime d) => '${'${d.hour}'.padLeft(2, '0')}:${'${d.minute}'.padLeft(2, '0')}';
    expect(free(), isTrue);
    expect(free(own: SpecialistSchedule(const [], [WorkingDay(request.start.weekday, '12:00', '13:00')])), isFalse);
    expect(free(away: [TimeOff('t', request.start, request.end, null)]), isFalse);
    // Starts the minute the request ends: inside the request's 15-minute buffer.
    final next = Appointment.fromJson({
      ...f.visit('9', 'confirmed', 1, 12, 'Маникюр', 'Айгерим С.', 7000),
      'slotStart': CityTime.toWire(request.end),
      'slotEnd': CityTime.toWire(request.end.add(const Duration(hours: 1))),
    });
    expect(hhmm(next.start), hhmm(request.end));
    expect(free(visits: [request, next]), isFalse);
  });

  testWidgets('a standing visit nobody takes asks to be assigned', (t) async {
    final f = FakeBeauty()..appointmentStatus = 'confirmed';
    final nobody = {...f.visit('5', 'confirmed', 1, 16, 'Брови', null, 5000)};
    final api = BeautyApi(
        baseUrl: 'http://beauty',
        send: (build) async => build().url.path.endsWith('/partner/appointments')
            ? http.Response.bytes(utf8.encode(jsonEncode([nobody])), 200)
            : f.send(build));
    await _pump(t, BeautyShell(api: api, settings: AppSettings(), onSignOut: () {}));
    await _tap(t, 'beauty-tab-bookings');
    expect(find.text('Назначить'), findsOneWidget);
    expect(find.text('Без мастера'), findsOneWidget);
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
    expect(find.byKey(const Key('commission')), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);
    // Week, month and quarter only, as on BZ-V3-172.
    expect(find.byKey(const Key('segment-3')), findsNothing);
    await _tap(t, 'segment-2');
    expect(find.byKey(const Key('paid-total')), findsOneWidget);
    await _tap(t, 'segment-0');
    expect(find.byKey(const Key('paid-total')), findsOneWidget);
  });

  testWidgets('the hub has the frame rows; settings, notifications, promo codes and sign-out stay reachable', (t) async {
    final f = FakeBeauty();
    var signedOut = false;
    await _pump(t, BeautyShell(api: f.api, settings: AppSettings(), onSignOut: () => signedOut = true));
    await _tap(t, 'beauty-tab-more');
    for (final row in ['services', 'salon', 'hours', 'finance', 'analytics', 'reviews', 'promos']) {
      expect(find.byKey(Key('more-$row')), findsOneWidget);
    }
    expect(find.byKey(const Key('more-notifications')), findsNothing);
    expect(find.byKey(const Key('beauty-sign-out')), findsNothing);
    expect(find.byKey(const Key('bell')), findsOneWidget);
    await _tap(t, 'more-settings');
    expect(find.byKey(const Key('set-lang-kk')), findsOneWidget);
    await _tap(t, 'open-support');
    // The salon's support answers for the salon, not for Home Services masters.
    expect(find.text('Чат поддержки пока не подключён.'), findsOneWidget);
    await t.tapAt(const Offset(5, 5));
    await t.pumpAndSettle();
    await _tap(t, 'sign-out');
    expect(signedOut, isTrue);
  });

  testWidgets('a category and translations chosen in their sheets are saved', (t) async {
    final f = FakeBeauty();
    await _pump(t, ServiceEditor(api: f.api, service: (await f.api.services()).first));
    await _tap(t, 'field-category');
    await _tap(t, 'pick-category-none');
    await _tap(t, 'translations');
    await t.enterText(find.byKey(const Key('field-titleEn')), 'Haircut');
    await _tap(t, 'translations-done');
    await _tap(t, 'save-service');
    final body = f.bodies['PUT /partner/services/s1'] as Map;
    expect(body['categoryId'], isNull);
    expect(body['titleEn'], 'Haircut');
    expect(body['titleKk'], 'Шаш қию');
  });

  test('Russian counts take the right form', () {
    const ru = BeautyStrings('ru');
    expect([for (final n in [1, 3, 5, 11, 21, 38]) ru.count('reviewWord', n)],
        ['1 отзыв', '3 отзыва', '5 отзывов', '11 отзывов', '21 отзыв', '38 отзывов']);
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
