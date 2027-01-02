import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_business/beauty/beauty_shell.dart';
import 'package:zangar_business/beauty/booking_screen.dart';
import 'package:zangar_business/beauty/money/finance_screen.dart';
import 'package:zangar_business/beauty/hours_screen.dart';
import 'package:zangar_business/beauty/media/gallery_screen.dart';
import 'package:zangar_business/beauty/reviews_screen.dart';
import 'package:zangar_business/beauty/salon_screen.dart';
import 'package:zangar_business/beauty/services_screen.dart';
import 'package:zangar_business/beauty/new_specialist_screen.dart';
import 'package:zangar_business/beauty/specialist_screen.dart';
import 'package:zangar_business/beauty/time_off_screen.dart';
import 'package:zangar_business/beauty/specialist_schedule_screen.dart';
import 'package:zangar_business/beauty/walk_in_screen.dart';
import 'package:zangar_business/shell/app_settings.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

import 'beauty_fake.dart';
import 'support/shot.dart';

const _phone = Size(390, 844);

String _day(int ahead) {
  final d = DateUtils.addDaysToDate(CityTime.now(), ahead);
  return 'day-${d.month}-${d.day}';
}

/// The fake bookings start tomorrow.
final _tomorrow = _day(1);

/// Client fields are filled so the captures show the layout of a server that sends them.
FakeBeauty _fake() => FakeBeauty()..withClient = true;

void main() {
  // An owner of both domains, so the headers carry the domain control as in Design V2.
  final domains = WorkspaceController(store: _Memory(), modules: [
    WorkspaceModule(domain: WorkspaceDomain.homeServices, probe: _Member(), builder: (_) => const SizedBox()),
    WorkspaceModule(domain: WorkspaceDomain.beauty, probe: _Member(), builder: (_) => const SizedBox()),
  ]);
  Widget shell(FakeBeauty f) => WorkspaceScope(
      controller: domains, child: BeautyShell(api: f.api, settings: AppSettings(), onSignOut: () {}));
  Future<void> beautySelected() async {
    await domains.load();
    await domains.select(WorkspaceDomain.beauty);
  }

  Future<void> Function(WidgetTester) taps(List<String> keys) => (t) async {
        await t.pumpAndSettle();
        for (final k in keys) {
          final target = k == 'free-first'
              ? find.byWidgetPredicate((w) => '${w.key}'.startsWith("[<'free-m")).first
              : find.byKey(Key(k));
          await t.ensureVisible(target);
          await t.pumpAndSettle();
          await t.tap(target);
          await t.pumpAndSettle();
        }
      };

  final shots = <String, (Widget Function(FakeBeauty), List<String>)>{
    // Seven working days, so the first request's time is inside working hours and the card can say so.
    'home': ((f) => shell(f..weekdays = 7), []),
    'home-today': ((f) => shell(f..firstDay = 0), []),
    'bookings': (shell, ['beauty-tab-bookings']),
    'booking-new': ((f) => BookingScreen(api: f.api, id: '1'), []),
    'booking-payment': ((f) => BookingScreen(api: f.api, id: '4'), []),
    'booking-assigned': ((f) => BookingScreen(api: (f..appointmentStatus = 'assigned'..firstDay = 0).api, id: '1'), []),
    'booking-running': ((f) => BookingScreen(api: (f..appointmentStatus = 'in_progress'..firstDay = 0..finalPrice = FakeBeauty.amounts()).api, id: '1'), []),
    'reschedule-accepted': ((f) => BookingScreen(api: (f..appointmentStatus = 'accepted'..firstDay = 0).api, id: '1'), ['act-reschedule', 'slot-16:00']),
    for (final (name, status, amounts) in [
      ('open', 'in_progress', FakeBeauty.amounts()),
      ('wait', 'in_progress', FakeBeauty.amounts(proposed: 12000, status: 'proposed')),
      ('accepted', 'in_progress', FakeBeauty.amounts(proposed: 12000, status: 'accepted', agreed: 12000)),
      ('declined', 'in_progress', FakeBeauty.amounts(proposed: 14000, status: 'declined', agreed: 12000)),
      ('done', 'completed', FakeBeauty.amounts(proposed: 12000, status: 'proposed')),
    ])
      'final-price-$name': ((f) => BookingScreen(api: (f..appointmentStatus = status..finalPrice = amounts).api, id: '1'), []),
    'final-price-input': ((f) => BookingScreen(api: (f..appointmentStatus = 'in_progress'..finalPrice = FakeBeauty.amounts()).api, id: '1'), ['final-price-edit']),
    'assign-sheet': ((f) => BookingScreen(api: f.api, id: '1'), ['act-master']),
    'cancel-dialog': ((f) => BookingScreen(api: (f..appointmentStatus = 'confirmed').api, id: '1'), ['act-cancel']),
    'decline-dialog': ((f) => BookingScreen(api: f.api, id: '1'), ['act-decline']),
    'no-show-dialog': ((f) => BookingScreen(api: (f..appointmentStatus = 'assigned'..firstDay = -1).api, id: '1'), ['act-no-show']),
    'reschedule': ((f) => BookingScreen(api: (f..appointmentStatus = 'confirmed').api, id: '1'), ['act-reschedule', 'slot-16:00']),
    'services': ((f) => ServicesScreen(api: f.api), []),
    'service-editor': ((f) => ServicesScreen(api: f.api), ['service-s1']),
    'services-frame': ((f) => ServicesScreen(api: (f..richServices = true).api), []),
    'team': (shell, ['beauty-tab-team']),
    'specialist': ((f) => SpecialistScreen(api: f.api, id: 'm3'), []),
    'time-off': ((f) => TimeOffScreen(api: f.api, specialist: _master), []),
    'calendar': (shell, ['beauty-tab-calendar', _tomorrow]),
    'calendar-today': ((f) => shell(f..firstDay = 0), ['beauty-tab-calendar']),
    'calendar-week': (shell, ['beauty-tab-calendar', 'view-week']),
    'calendar-month': (shell, ['beauty-tab-calendar', 'view-month']),
    'block-time': ((f) => shell(f..weekdays = 7), ['beauty-tab-calendar', _day(7), 'free-first', 'free-block']),
    // Next week: late in the day or on a Sunday there is no free window left today.
    'free-window': ((f) => shell(f..weekdays = 7), ['beauty-tab-calendar', _day(7), 'free-first']),
    'filters': (shell, ['beauty-tab-bookings', 'calendar-filters']),
    'finance': (shell, ['beauty-tab-more', 'more-finance']),
    'finance-paid': ((f) => FinanceScreen(api: (f..paymentStatus = 'succeeded').api), []),
    'analytics': (shell, ['beauty-tab-more', 'more-analytics']),
    'notifications': (shell, ['beauty-tab-more', 'bell']),
    'settings': (shell, ['beauty-tab-more', 'more-settings']),
    'hub': (shell, ['beauty-tab-more']),
    'gallery': ((f) => GalleryScreen(api: f.api, service: _service), []),
    'more': (shell, ['beauty-tab-more']),
    'walk-in': ((f) => WalkInScreen(api: f.api), ['visit-services', 'visit-service-s1', 'visit-services-done', 'slot-16:00']),
    'master-schedule': ((f) => SpecialistScheduleScreen(api: f.api, specialist: _master), ['own-day-2']),
    'salon': ((f) => SalonScreen(api: f.api), []),
    'hours': ((f) => HoursScreen(api: f.api), []),
    'new-specialist': ((f) => NewSpecialistScreen(api: f.api), []),
    'invite': ((f) => SpecialistScreen(api: f.api, id: 'm3'), ['make-invite']),
    'absence-sheet': ((f) => TimeOffScreen(api: f.api, specialist: _master), ['add-time-off']),
    'reviews': ((f) => ReviewsScreen(api: f.api), []),
  };

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final MapEntry(key: name, value: (screen, keys)) in shots.entries) {
      testWidgets('capture $name ${mode.name}', (t) async {
        await beautySelected();
        await captureScreen(t, '$name--${mode.name}', keys.firstOrNull?.startsWith('beauty-tab') == true || name.startsWith('home') ? screen(_fake()) : _pushed(screen(_fake())), logical: _phone, mode: mode, settle: taps(keys));
      }, skip: !shotsEnabled);
    }
  }

  testWidgets('capture states and switcher', (t) async {
    await beautySelected();
    await captureScreen(t, 'home--empty', shell(FakeBeauty(empty: true)), logical: _phone);
    await captureScreen(t, 'home--offline', KeyedSubtree(key: UniqueKey(), child: shell(FakeBeauty()..offline = true)), logical: _phone);
    await captureScreen(t, 'home--error',
        KeyedSubtree(key: UniqueKey(), child: shell(FakeBeauty()..refusals['GET /partner/me'] = (500, 'x'))), logical: _phone);
    await captureScreen(t, 'home--kk', KeyedSubtree(key: UniqueKey(), child: shell(FakeBeauty())), logical: _phone, locale: const Locale('kk'));
    final controller = WorkspaceController(store: _Memory(), modules: [
      WorkspaceModule(domain: WorkspaceDomain.homeServices, probe: _Member(), builder: (_) => const SizedBox()),
      WorkspaceModule(domain: WorkspaceDomain.beauty, probe: _Member(), builder: (_) => const SizedBox()),
    ]);
    await controller.load();
    await captureScreen(t, 'switcher', Scaffold(body: Align(alignment: Alignment.bottomCenter, child: WorkspaceSwitcherSheet(workspaces: controller.workspaces, current: controller.current.domain))), logical: _phone);
  }, skip: !shotsEnabled);
}

/// Shows [screen] as a pushed route, the way the app opens it.
Widget _pushed(Widget screen) => Navigator(
      onGenerateInitialRoutes: (_, _) => [
        MaterialPageRoute<void>(builder: (_) => const SizedBox()),
        MaterialPageRoute<void>(builder: (_) => screen),
      ],
    );

const _service = SalonService('s1', 'Стрижка и укладка', null, null, false, 9000, 90, 15, true, false);
const _master = Specialist('m1', 'Айгерим С.', null, true, true, true, null, false);

class _Member implements MembershipProbe {
  @override
  Future<MembershipResult> check() async => const MembershipResult(Membership.member, name: 'Салон «Лаванда»');
}

class _Memory implements WorkspaceStore {
  @override
  Future<String?> read(String key) async => null;
  @override
  Future<void> write(String key, String value) async {}
  @override
  Future<void> delete(String key) async {}
}
