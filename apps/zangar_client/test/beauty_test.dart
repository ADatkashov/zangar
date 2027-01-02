import 'package:zangar_client/beauty/beauty_module.dart';
import 'package:zangar_client/beauty/invite_screen.dart';
import 'package:zangar_client/account/account_widgets.dart' show AccountHeader;
import 'package:zangar_design/zangar_design.dart' show ZV31IconButton;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/app.dart';
import 'package:zangar_client/checkout/location.dart';
import 'package:zangar_client/marketing/growth_api.dart';
import 'package:zangar_client/ui/strings_booking.dart' show formatPrice;
import 'package:zangar_client/verticals/vertical_module.dart';

import 'beauty_fakes.dart';
import 'booking_test.dart' show fixedNow, pause, signedIn;
import 'orders_fakes.dart';
import 'support.dart';
import 'support/shell_steps.dart';
import 'support/stars.dart';

Future<void> tapKey(WidgetTester t, String key) async {
  final finder = find.byKey(Key(key));
  if (finder.evaluate().isEmpty) {
    await t.scrollUntilVisible(finder, 200, scrollable: find.byType(Scrollable).first);
  }
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await pause(t);
}

/// Scrolls the vertical list [list] until [key] is built.
Future<void> reveal(WidgetTester t, String list, String key) async {
  final scrollable = find.descendant(of: find.byKey(Key(list)), matching: find.byType(Scrollable)).first;
  await t.scrollUntilVisible(find.byKey(Key(key)), 200, scrollable: scrollable);
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

/// Opens the invite-code screen (127:105039) from the profile tab.
Future<void> openInvite(WidgetTester t) async {
  final context = t.element(find.byKey(const Key('profile-list')));
  final module = VerticalScope.read(context).byCode('beauty')! as BeautyModule;
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => InviteScreen(store: module.store)));
  await t.pumpAndSettle();
}

Future<void> openBeauty(WidgetTester t) async {
  await tapOnHome(t, 'vertical-beauty');
  await pause(t);
}

/// Picks (or drops) a category on the filters screen.
Future<void> chooseCategory(WidgetTester t, String code) async {
  await openFilters(t);
  await tapKey(t, 'category-$code');
  await tapKey(t, 'filters-apply');
}

Future<void> openFilters(WidgetTester t) async {
  await t.tap(find.byTooltip('Фильтры'));
  await pause(t);
}

/// From the chosen services to the screen with the days and times.
Future<void> chooseTime(WidgetTester t) async {
  await tapKey(t, 'booking-time');
}

Future<Harness> start(WidgetTester t, FakeBeauty beauty, {bool enabled = true, FakeOrdersApi? orders, Widget Function(Widget)? wrap, String lang = 'ru', Size size = const Size(400, 900), double textScale = 1}) => signedIn(
      t,
      BeautyEnabledBackend(beauty: enabled),
      openServices: false,
      wrap: wrap,
      lang: lang,
      size: size,
      textScale: textScale,
      modules: [beauty.module()],
      orders: orders ?? FakeOrdersApi([]),
    );

/// The signed-in backend with marketing: what the Beauty screens report.
class _GrowthBackend extends BeautyEnabledBackend implements GrowthApi {
  final events = <String>[];

  @override
  Future<void> reportEvent(String name, {required String dedupeKey, Map<String, Object> props = const {}, String service = homeServicesDirection}) async {
    if (service == beautyDirection) events.add('$name $props');
  }

  @override
  Future<void> attributionTouch(String source, String medium) async {}
}

void main() {
  testWidgets('real Beauty actions are reported as Beauty events, without typed text', (t) async {
    final growth = _GrowthBackend();
    await signedIn(t, growth, openServices: false, modules: [FakeBeauty().module()], orders: FakeOrdersApi([]));
    await openBeauty(t);
    await chooseCategory(t, 'hair');
    await chooseCategory(t, 'hair');
    await t.enterText(find.byKey(const Key('beauty-search')), 'aru');
    await t.pump(const Duration(milliseconds: 400));
    await pause(t);
    await reveal(t, 'beauty-catalog', 'salon-s1');
    await tapKey(t, 'salon-s1');
    await reveal(t, 'salon-page', 'service-o1');
    await tapKey(t, 'service-o1');
    await chooseTime(t);
    await reveal(t, 'time-page', 'slot-16:00');
    await tapKey(t, 'slot-16:00');
    await tapKey(t, 'booking-book');
    expect(growth.events.where((e) => e.startsWith('category_viewed')), ['category_viewed {category: c1}']);
    expect(growth.events.where((e) => e.startsWith('search_performed')).single, isNot(contains('aru')));
    expect(growth.events.last, 'booking_started {service: o1}');
  });

  testWidgets('Beauty needs both the server and the build', (t) async {
    await start(t, FakeBeauty(), enabled: false);
    expect(find.byKey(const Key('vertical-beauty')), findsNothing);
  });

  testWidgets('a build without a Beauty URL never offers it, even when the server does', (t) async {
    await signedIn(t, BeautyEnabledBackend(), openServices: false, orders: FakeOrdersApi([]));
    expect(find.byKey(const Key('vertical-beauty')), findsNothing);
  });

  testWidgets('catalog: categories, search, filters and honest empty, offline and location states', (t) async {
    final beauty = FakeBeauty();
    await start(t, beauty);
    await openBeauty(t);
    expect(find.text('Salon Aru'), findsOneWidget);
    await chooseCategory(t, 'hair');
    expect(beauty.requests.last.url.queryParameters['categoryId'], 'c1');
    await tapKey(t, 'chip-today');
    expect(beauty.requests.last.url.queryParameters['availableToday'], 'true');
    await tapKey(t, 'chip-near');
    expect(find.text('Не удалось определить местоположение'), findsOneWidget);
    expect(beauty.requests.where((r) => r.url.queryParameters['sort'] == 'distance'), isEmpty);

    await t.enterText(find.byKey(const Key('beauty-search')), 'zzz');
    await t.pump(const Duration(milliseconds: 400));
    await pause(t);
    await reveal(t, 'beauty-catalog', 'beauty-empty');

    beauty.offline = true;
    await t.enterText(find.byKey(const Key('beauty-search')), 'aru');
    await t.pump(const Duration(milliseconds: 400));
    await pause(t);
    await reveal(t, 'beauty-catalog', 'beauty-error');
    expect(find.text('Нет связи с интернетом'), findsOneWidget);
  });

  testWidgets('nearby sends the position once it is allowed', (t) async {
    final beauty = FakeBeauty();
    await signedIn(t, BeautyEnabledBackend(), openServices: false, modules: [beauty.module(location: const NoLocation(LocationStatus.ok))]);
    await openBeauty(t);
    await tapKey(t, 'chip-near');
    expect(beauty.requests.last.url.queryParameters['sort'], 'distance');
    expect(beauty.requests.last.url.queryParameters['lat'], '43.24');
  });

  testWidgets('book several services with a chosen master, then see the visit in «Заказы»', (t) async {
    final beauty = FakeBeauty();
    await start(t, beauty);
    await openBeauty(t);
    await reveal(t, 'beauty-catalog', 'salon-s1');
    await tapKey(t, 'salon-s1');
    expect(find.byKey(const Key('booking-book')), findsNothing);
    await reveal(t, 'salon-page', 'service-o1');
    await tapKey(t, 'service-o1');
    await reveal(t, 'salon-page', 'service-o2');
    await tapKey(t, 'service-o2');
    expect(find.byKey(const Key('booking-total')), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const Key('booking-total'))).data, 'от ${formatPrice(10000)}');
    await tapKey(t, 'booking-time');
    await tapKey(t, 'master-m1');
    await reveal(t, 'time-page', 'slot-16:00');
    await tapKey(t, 'slot-16:00');
    final slotQuery = beauty.requests.lastWhere((r) => r.url.path.endsWith('/slots')).url;
    expect(slotQuery.queryParametersAll['serviceIds'], ['o1', 'o2']);
    expect(slotQuery.queryParameters['specialistId'], 'm1');
    await tapKey(t, 'booking-book');
    expect(find.byKey(const Key('booking-summary')), findsOneWidget);
    expect(find.byKey(const Key('booking-contact-note')), findsOneWidget);
    await tapKey(t, 'booking-confirm');
    final post = beauty.requests.firstWhere((r) => r.method == 'POST' && r.url.path.endsWith('/consumer/appointments'));
    expect(post.headers['Idempotency-Key'], matches(RegExp(r'^[a-f0-9]{32}$')));
    expect(beauty.bodies[beauty.requests.indexOf(post)], {'serviceIds': ['o1', 'o2'], 'specialistId': 'm1', 'slotStart': '2026-12-05T16:00:00+05:00'});
    expect(find.byKey(const Key('appointment-page')), findsOneWidget);
  });

  testWidgets('a taken slot returns to the time screen with the reason and fresh times', (t) async {
    final beauty = FakeBeauty()..failures['POST /consumer/appointments'] = 'slot_taken';
    await start(t, beauty);
    await openBeauty(t);
    await reveal(t, 'beauty-catalog', 'salon-s1');
    await tapKey(t, 'salon-s1');
    await reveal(t, 'salon-page', 'service-o1');
    await tapKey(t, 'service-o1');
    await chooseTime(t);
    await reveal(t, 'time-page', 'slot-16:00');
    await tapKey(t, 'slot-16:00');
    final before = beauty.requests.where((r) => r.url.path.endsWith('/slots')).length;
    await tapKey(t, 'booking-book');
    await tapKey(t, 'booking-confirm');
    expect(find.text('Это время уже занято'), findsOneWidget);
    expect(find.text('Выберите другое.'), findsOneWidget);
    expect(find.byKey(const Key('time-page')), findsOneWidget);
    expect(beauty.requests.where((r) => r.url.path.endsWith('/slots')).length, greaterThan(before));
  });

  testWidgets('a guest sees real free times but signs in to keep a favourite', (t) async {
    final beauty = FakeBeauty();
    final h = Harness();
    t.view.physicalSize = const Size(400, 900) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    await t.pumpWidget(ZangarApp(controller: h.controller, catalog: BeautyEnabledBackend(), api: BeautyEnabledBackend(), orders: FakeOrdersApi([]), ordersPoll: Duration.zero, now: () => fixedNow, verticals: VerticalRegistry([beauty.module()])));
    await h.controller.bootstrap();
    await t.pumpAndSettle();
    await openBeauty(t);
    await reveal(t, 'beauty-catalog', 'salon-s1');
    // 127:104758 draws no heart on a card: saving is on the salon's «Инфо».
    expect(find.byKey(const Key('salon-heart-s1')), findsNothing);
    await tapKey(t, 'salon-s1');
    await reveal(t, 'salon-page', 'salon-tab-about');
    await tapKey(t, 'salon-tab-about');
    await reveal(t, 'salon-page', 'salon-favorite');
    await tapKey(t, 'salon-favorite');
    expect(find.byKey(const Key('auth-guard-reason')), findsOneWidget);
    await tapKey(t, 'auth-guard-cancel');
    await reveal(t, 'salon-page', 'salon-tab-services');
    await tapKey(t, 'salon-tab-services');
    await reveal(t, 'salon-page', 'service-o1');
    await tapKey(t, 'service-o1');
    await chooseTime(t);
    await reveal(t, 'time-page', 'slot-16:00');
    expect(beauty.requests.where((r) => r.url.path.contains('/consumer/')), isEmpty);
    await tapKey(t, 'slot-16:00');
    await tapKey(t, 'booking-book');
    await tapKey(t, 'booking-confirm');
    expect(find.byKey(const Key('auth-guard-reason')), findsOneWidget);
    expect(beauty.requests.where((r) => r.method == 'POST'), isEmpty);
  });

  testWidgets('«Заказы» mixes directions; a visit can be cancelled', (t) async {
    final beauty = FakeBeauty()..appointments = [appointment()];
    await start(t, beauty, orders: FakeOrdersApi([]));
    await tapKey(t, 'tab-requests');
    expect(find.byKey(const Key('beauty-order-a1')), findsOneWidget);
    expect(find.bySemanticsLabel('Активные, 1'), findsOneWidget);
    // 127:104109 draws no direction chips: every direction is in one list.
    expect(find.byKey(const Key('orders-filter-all')), findsNothing);
    await tapKey(t, 'beauty-order-a1');
    expect(find.text('Запись №BK-101'), findsOneWidget);
    await reveal(t, 'appointment-page', 'appointment-cancel');
    await tapKey(t, 'appointment-cancel');
    await tapKey(t, 'cancel-yes');
    final cancel = beauty.requests.firstWhere((r) => r.url.path.endsWith('/cancel'));
    expect(cancel.url.queryParameters['expectedVersion'], '3');
    expect(beauty.appointments.single['status'], 'cancelled');
    expect(find.byKey(const Key('appointment-cancel')), findsNothing);
  });

  testWidgets('reschedule keeps the services and specialist', (t) async {
    final beauty = FakeBeauty()..appointments = [appointment()];
    await start(t, beauty);
    await tapKey(t, 'tab-requests');
    await tapKey(t, 'beauty-order-a1');
    await reveal(t, 'appointment-page', 'appointment-reschedule');
    await tapKey(t, 'appointment-reschedule');
    await tapKey(t, 'slot-17:00');
    await tapKey(t, 'reschedule-confirm');
    expect(beauty.appointments.single['slotStart'], '2026-12-05T17:00:00+05:00');
    expect(beauty.count('GET', '/consumer/appointments/a1/reschedule-slots'), greaterThan(0));
  });

  testWidgets('after the visit: pay the salon directly and review', (t) async {
    final beauty = FakeBeauty()..appointments = [appointment(status: 'completed', start: '2026-12-02T14:00:00+05:00')];
    final growth = _GrowthBackend();
    await signedIn(t, growth, openServices: false, modules: [beauty.module()], orders: FakeOrdersApi([]));
    await tapKey(t, 'tab-requests');
    await tapKey(t, 'orders-tab-completed');
    await tapKey(t, 'beauty-order-a1');
    await reveal(t, 'appointment-page', 'pay-transfer');
    await tapKey(t, 'pay-transfer');
    expect(growth.events, ['payment_method_selected {method: transfer}']);
    await reveal(t, 'appointment-page', 'payment-claim');
    await tapKey(t, 'payment-claim');
    await reveal(t, 'appointment-page', 'payment-processing');
    // A visit completes without the client's confirmation.
    expect(find.byKey(const Key('appointment-complete')), findsNothing);
    await reveal(t, 'appointment-page', 'appointment-review');
    await tapKey(t, 'appointment-review');
    await t.tap(star(5));
      await t.pumpAndSettle();
    await tapKey(t, 'beReviewQuality');
    await tapKey(t, 'review-send');
    expect(beauty.count('POST', '/consumer/appointments/a1/review'), 1);
    expect(find.byKey(const Key('appointment-review')), findsNothing);
  });

  testWidgets('an open visit follows a change announced by the server feed, once per signal', (t) async {
    final beauty = FakeBeauty()..appointments = [appointment(status: 'pending')];
    await start(t, beauty);
    await tapKey(t, 'tab-requests');
    await tapKey(t, 'beauty-order-a1');
    final reads = beauty.count('GET', '/consumer/appointments/a1');
    Future<void> tick() async {
      await t.pump(const Duration(seconds: 21));
      await t.pumpAndSettle();
    }

    await tick();
    expect(beauty.count('GET', '/consumer/appointments/a1'), reads); // nothing announced: the visit is not re-read
    beauty
      ..appointments = [appointment(status: 'cancelled')]
      ..failVisitReads = 1
      ..signals = [
        {'id': 5, 'topic': 'appointment', 'action': 'cancel', 'appointmentId': 'a1', 'occurredAt': '2026-12-03T07:00:00+05:00'}
      ];
    await tick(); // the read fails: the announced change is not forgotten
    await tick();
    expect(beauty.count('GET', '/consumer/appointments/a1'), reads + 2);
    expect(find.byKey(const Key('appointment-cancel')), findsNothing);
    await tick(); // the server repeats recent events: no further read
    expect(beauty.count('GET', '/consumer/appointments/a1'), reads + 2);
  });

  testWidgets('a reviewed visit shows the client their own review and its moderation state', (t) async {
    final beauty = FakeBeauty()
      ..appointments = [appointment(status: 'completed', start: '2026-12-02T14:00:00+05:00', reviewed: true)]
      ..ownReview = {'rating': 4, 'comment': 'Отличный мастер', 'serviceTitle': 'Женская стрижка', 'specialistName': 'Дана', 'published': false, 'createdAt': '2026-12-02T17:00:00+05:00'};
    await start(t, beauty);
    await tapKey(t, 'tab-requests');
    await tapKey(t, 'orders-tab-completed');
    await tapKey(t, 'beauty-order-a1');
    await reveal(t, 'appointment-page', 'own-review');
    expect(find.text('Отличный мастер'), findsOneWidget);
    expect(find.text('Отзыв не опубликован'), findsOneWidget);
    expect(find.byIcon(Icons.star_rounded), findsNWidgets(4));
  });

  testWidgets('favourites, notifications and the invite code', (t) async {
    final beauty = FakeBeauty()
      ..favorites = [salonCard()]
      ..appointments = [appointment()]
      ..notices = [
        {'id': 7, 'appointmentId': 'a1', 'appointmentNumber': 'BK-101', 'serviceTitle': 'Женская стрижка', 'action': 'confirm', 'status': 'confirmed', 'at': '2026-12-03T07:00:00+05:00', 'read': false, 'detail': null},
      ];
    await start(t, beauty);
    await tapKey(t, 'tab-profile');
    await tapKey(t, 'menu-favorites');
    await tapKey(t, 'favorites-tab-beauty');
    expect(find.text('Salon Aru'), findsOneWidget);
    await tapKey(t, 'salon-heart-s1');
    expect(beauty.count('DELETE', '/consumer/favorites/salons/s1'), 1);
    expect(find.byKey(const Key('beauty-favorites-empty')), findsOneWidget);
    await t.tap(find.descendant(of: find.byType(AccountHeader), matching: find.byType(ZV31IconButton)));
    await t.pumpAndSettle();
    // With nothing saved the screen has only the frame's two tabs.
    await tapKey(t, 'menu-favorites');
    expect(find.byKey(const Key('favorites-tab-beauty')), findsNothing);
    await t.tap(find.descendant(of: find.byType(AccountHeader), matching: find.byType(ZV31IconButton)));
    await t.pumpAndSettle();

    // The Profile frame has no entry for the invite code, so the screen is opened directly.
    expect(find.byKey(const Key('menu-invite')), findsNothing);
    await openInvite(t);
    await t.enterText(find.byKey(const Key('invite-code')), 'ABC123');
    await t.pump();
    await tapKey(t, 'invite-send');
    expect(find.byKey(const Key('invite-done')), findsOneWidget);
  });

  testWidgets('signing out forgets the salon visits', (t) async {
    final beauty = FakeBeauty()..appointments = [appointment()];
    final module = beauty.module();
    final h = await signedIn(t, BeautyEnabledBackend(), openServices: false, modules: [module], orders: FakeOrdersApi([]));
    await pause(t);
    expect(module.store.appointments, hasLength(1));
    await h.controller.logout();
    await pause(t);
    expect(module.store.appointments, isEmpty);
    expect(module.unread, 0);
  });

  for (final lang in ['ru', 'kk', 'en']) {
    testWidgets('booking path renders at 200% text on a narrow phone ($lang)', (t) async {
      final beauty = FakeBeauty();
      await start(t, beauty, lang: lang, size: const Size(360, 800), textScale: 2);
      await openBeauty(t);
      await reveal(t, 'beauty-catalog', 'salon-s1');
      await tapKey(t, 'salon-s1');
      await reveal(t, 'salon-page', 'service-o1');
      await tapKey(t, 'service-o1');
      await chooseTime(t);
    await reveal(t, 'time-page', 'slot-16:00');
      await tapKey(t, 'slot-16:00');
      await tapKey(t, 'booking-book');
      await tapKey(t, 'booking-confirm');
      expect(find.byKey(const Key('appointment-page')), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('a promo code is previewed at booking, applied to the visit and removable', (t) async {
    final beauty = FakeBeauty()..promoEnabled = true;
    await start(t, beauty);
    await openBeauty(t);
    await tapKey(t, 'salon-s1');
    await reveal(t, 'salon-page', 'service-o1');
    await tapKey(t, 'service-o1');
    await chooseTime(t);
    await reveal(t, 'time-page', 'slot-16:00');
    await tapKey(t, 'slot-16:00');
    await tapKey(t, 'booking-book');

    await reveal(t, 'booking-summary', 'promo-row');
    await tapKey(t, 'promo-row');
    await reveal(t, 'booking-summary', 'promo-field');
    await t.enterText(find.byKey(const Key('promo-field')), 'nope');
    await tapKey(t, 'promo-apply');
    expect(find.text('Промокод не найден'), findsOneWidget);
    await t.enterText(find.byKey(const Key('promo-field')), 'SPRING');
    await tapKey(t, 'promo-apply');
    expect(find.text('К оплате ${formatPrice(5000)}'), findsOneWidget);
    expect(beauty.count('PUT', '/consumer/appointments/new/promo'), 0);

    await tapKey(t, 'booking-confirm');
    expect(beauty.count('PUT', '/consumer/appointments/new/promo'), 1);
    await reveal(t, 'appointment-page', 'promo-remove');
    await tapKey(t, 'promo-remove');
    expect(beauty.count('DELETE', '/consumer/appointments/new/promo'), 1);
    await reveal(t, 'appointment-page', 'promo-field');
  });

  testWidgets('with promo codes switched off there is no field', (t) async {
    final beauty = FakeBeauty()..appointments = [appointment()];
    await start(t, beauty);
    await tapKey(t, 'tab-requests');
    await tapKey(t, 'beauty-order-a1');
    expect(find.byKey(const Key('promo-box')), findsNothing);
  });

  testWidgets('a server that has the direction switched off hides it', (t) async {
    final beauty = FakeBeauty()..enabled = false;
    await start(t, beauty);
    await pause(t);
    expect(find.byKey(const Key('vertical-beauty')), findsNothing);
  });

  testWidgets('the cancellation window decides which buttons exist', (t) async {
    final beauty = FakeBeauty()
      ..appointments = [appointment()]
      ..policy = {'cancellable': false, 'reschedulable': false, 'until': null};
    await start(t, beauty);
    await tapKey(t, 'tab-requests');
    await tapKey(t, 'beauty-order-a1');
    await reveal(t, 'appointment-page', 'appointment-policy');
    expect(find.byKey(const Key('appointment-cancel')), findsNothing);
    expect(find.byKey(const Key('appointment-reschedule')), findsNothing);
  });

  testWidgets('a full day offers the nearest free one, and contacts can be hidden', (t) async {
    final beauty = FakeBeauty()..slots = [];
    await start(t, beauty);
    await openBeauty(t);
    await reveal(t, 'beauty-catalog', 'salon-s1');
    await tapKey(t, 'salon-s1');
    await reveal(t, 'salon-page', 'service-o1');
    await tapKey(t, 'service-o1');
    await chooseTime(t);
    await reveal(t, 'time-page', 'slots-next');
    await tapKey(t, 'slots-next');
    expect(beauty.requests.lastWhere((r) => r.url.path.endsWith('/slots')).url.queryParameters['date'], '2026-12-07');
    await t.state<NavigatorState>(find.byType(Navigator).first).maybePop();
    await t.state<NavigatorState>(find.byType(Navigator).first).maybePop();
    await t.state<NavigatorState>(find.byType(Navigator).first).maybePop();
    await t.pumpAndSettle();
    await tapKey(t, 'tab-profile');
    await reveal(t, 'profile-list', 'menu-settings');
    await tapKey(t, 'menu-settings');
    await tapKey(t, 'settings-confidentiality');
    await reveal(t, 'privacy', 'menu-hide-contact');
    await tapKey(t, 'menu-hide-contact');
    await tapKey(t, 'hide-contact-yes');
    expect(beauty.count('DELETE', '/consumer/client-contact'), 1);
  });

  testWidgets('older visits are read page by page, and a refresh keeps them', (t) async {
    final beauty = FakeBeauty()
      ..pageSize = 1
      ..appointments = [appointment(), appointment()..['id'] = 'a2'];
    await start(t, beauty);
    await tapKey(t, 'tab-requests');
    expect(find.byKey(const Key('beauty-order-a2')), findsNothing);
    await tapKey(t, 'orders-more-beauty');
    expect(find.byKey(const Key('beauty-order-a2'), skipOffstage: false), findsOneWidget);
    expect(find.byKey(const Key('orders-more-beauty')), findsNothing);
    expect(beauty.requests.lastWhere((r) => r.url.path.endsWith('/consumer/appointments')).url.queryParameters['page'], '1');
  });
}
