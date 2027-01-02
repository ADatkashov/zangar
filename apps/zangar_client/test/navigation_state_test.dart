import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/auth/auth_controller.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/orders/orders_models.dart' show OrdersTab;

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'guest_test.dart' show bootGuest;
import 'navigation_test.dart' show systemBack;
import 'orders_fakes.dart';
import 'orders_test.dart' show tapKey;
import 'support.dart' show nativeSignIn;
import 'support/shell_steps.dart';
import 'support/stars.dart';

/// Navigation completion criteria of the Client app (docs/production/client/NAVIGATION_MAP.md): per-tab state, Back from
/// nested screens, the unsaved-changes warning, post-auth resume and "no duplicate screens".

ServiceOffer _svc(int i) => ServiceOffer(id: 's$i', title: 'Услуга $i', summary: 'Описание $i', priceFromTenge: 5000 + i, masterName: 'Мастер', categoryId: i.isEven ? 'k1' : 'k2');

double _offset(WidgetTester t, Finder scrollView) => t.state<ScrollableState>(find.descendant(of: scrollView, matching: find.byType(Scrollable)).first).position.pixels;

Future<void> _tabTo(WidgetTester t, String tab) async {
  await t.tap(find.byKey(Key(tab)));
  await pause(t);
}

Future<void> _openOrderForm(WidgetTester t, {required String button}) async {
  await _tabTo(t, 'tab-requests');
  await tapKey(t, 'orders-tab-completed');
  await tapKey(t, 'order-card-c1');
  await tapKey(t, button);
}

void main() {
  group('1. tab switching preserves per-tab state', () {
    testWidgets('catalog filter and search text, catalog and orders scroll, orders tab survive switching tabs', (t) async {
      final b = FakeBackend(services: [for (var i = 0; i < 30; i++) _svc(i)]);
      final orders = FakeOrdersApi([for (var i = 0; i < 12; i++) completedOrder('o$i')]);
      await signedIn(t, b, openServices: false, orders: orders, size: const Size(400, 800));

      // Catalog: choose a category, type a query, scroll the (long) result list.
      await openCatalogTab(t);
      await t.tap(find.byKey(const Key('catalog-filter-k1')));
      await pause(t);
      await t.enterText(find.byKey(const Key('catalog-search')), 'Услуга');
      await pause(t);
      final catalog = find.byKey(const Key('catalog'));
      t.state<ScrollableState>(find.descendant(of: catalog, matching: find.byType(Scrollable)).first).position.jumpTo(300);
      await t.pump();
      final catalogOffset = _offset(t, catalog);
      expect(catalogOffset, greaterThan(100));
      final shownBefore = find.textContaining('Услуга ').evaluate().length;

      // Orders: pick the "completed" tab, scroll its list.
      await _tabTo(t, 'tab-requests');
      await tapKey(t, 'orders-tab-completed');
      final ordersList = find.byWidgetPredicate((w) => w is ListView && w.scrollDirection == Axis.vertical).last;
      t.state<ScrollableState>(find.descendant(of: ordersList, matching: find.byType(Scrollable)).first).position.jumpTo(400);
      await t.pump();
      final ordersOffset = _offset(t, ordersList);
      expect(ordersOffset, greaterThan(100));

      // Round trip through Profile and Home.
      await _tabTo(t, 'tab-profile');
      await _tabTo(t, 'tab-home');
      await openCatalogTab(t);
      expect((t.widget(find.byKey(const Key('catalog-search'))) as TextField).controller!.text, 'Услуга');
      expect(_offset(t, catalog), catalogOffset);
      expect(find.textContaining('Услуга ').evaluate().length, shownBefore);
      expect(find.byKey(const Key('service-s0')), findsNothing); // s0 is scrolled out, s1 (k2) never matched: the filter is still k1

      await _tabTo(t, 'tab-requests');
      expect(find.byKey(const Key('order-card-o0')), findsNothing); // the list is still scrolled
      expect(_offset(t, ordersList), ordersOffset);
      expect(find.byWidgetPredicate((w) => w.key.toString().contains('order-card-')), findsWidgets); // the completed tab is still shown, scrolled
      expect(orders.lastTab, OrdersTab.completed);
    });

    testWidgets('Back from the catalog returns to the hub, then Home, and the catalog keeps its query', (t) async {
      await signedIn(t, FakeBackend(services: [for (var i = 0; i < 4; i++) _svc(i)]), openServices: false);
      await openCatalogTab(t);
      await t.enterText(find.byKey(const Key('catalog-search')), 'Услуга 2');
      await pause(t);
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('services-hub')), findsOneWidget);
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('super-home')), findsOneWidget);
      await openCatalogTab(t);
      expect((t.widget(find.byKey(const Key('catalog-search'))) as TextField).controller!.text, 'Услуга 2');
    });
  });

  group('2. Back from nested screens returns to the previous screen with its state, never closes the app', () {
    testWidgets('catalog -> service details -> checkout -> address: Back x3 returns to the catalog with filter and query intact', (t) async {
      final b = FakeBackend(services: [electrician]);
      await signedIn(t, b, openServices: false);
      await openCatalogTab(t);
      await t.tap(find.byKey(const Key('catalog-filter-k1')));
      await pause(t);
      await t.enterText(find.byKey(const Key('catalog-search')), 'Электр');
      await pause(t);
      await tapKey(t, 'service-el');
      expect(find.byKey(const Key('service-details')), findsOneWidget);
      await tapKey(t, 'order-button');
      expect(find.byKey(const Key('checkout-details')), findsOneWidget);
      await tapKey(t, 'checkout-time');
      await tapKey(t, 'slot-14:00');
      await tapKey(t, 'checkout-description-row');
      await t.enterText(find.byKey(const Key('checkout-description')).first, 'Не работает розетка');
      await tapKey(t, 'checkout-next');
      await tapKey(t, 'checkout-address-row');
      expect(find.byKey(const Key('checkout-address')), findsOneWidget);

      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('checkout-details')), findsOneWidget);
      // The draft is kept by the shared checkout controller: nothing typed on a page is lost by going back.
      expect(find.textContaining('Не работает розетка'), findsOneWidget);
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('service-details')), findsOneWidget);
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('catalog')), findsOneWidget);
      expect((t.widget(find.byKey(const Key('catalog-search'))) as TextField).controller!.text, 'Электр');
      expect(find.byKey(const Key('service-el')), findsOneWidget);
      expect(await systemBack(t), isFalse); // catalog -> the Services hub
      expect(find.byKey(const Key('services-hub')), findsOneWidget);
      expect(await systemBack(t), isFalse); // Services -> Home, still not an exit
      expect(find.byKey(const Key('super-home')), findsOneWidget);
    });

    testWidgets('catalog -> favourites: Back returns to the catalog with its query', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await openCatalogTab(t);
      await t.enterText(find.byKey(const Key('catalog-search')), 'Электр');
      await pause(t);
      await tapKey(t, 'catalog-favorites-open');
      expect(find.byKey(const Key('favorites-screen')), findsOneWidget);
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('favorites-screen')), findsNothing);
      expect((t.widget(find.byKey(const Key('catalog-search'))) as TextField).controller!.text, 'Электр');
    });

    testWidgets('profile -> favourites: Back returns to the profile tab', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await _tabTo(t, 'tab-profile');
      await tapKey(t, 'menu-favorites');
      expect(find.byKey(const Key('favorites-screen')), findsOneWidget);
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('profile-list')), findsOneWidget);
    });

    testWidgets('orders -> order -> dispute thread: Back returns to the order, then to the same orders tab', (t) async {
      final backend = FakeBackend(services: [electrician])..disputeList.add(const Dispute(id: 'd1', reason: DisputeReason.quality, description: 'Течёт', status: DisputeStatus.open));
      final orders = FakeOrdersApi([completedOrder('c1')..disputeOpen = true]);
      await signedIn(t, backend, openServices: false, orders: orders);
      await _tabTo(t, 'tab-requests');
      await tapKey(t, 'orders-tab-completed');
      await tapKey(t, 'order-card-c1');
      await tapKey(t, 'history-dispute-open');
      expect(find.byKey(const Key('thread-screen')), findsOneWidget);
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('order-history')), findsOneWidget);
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('orders-title')), findsOneWidget);
      expect(find.byKey(const Key('order-card-c1')), findsOneWidget); // the "completed" tab is still selected
    });
  });

  group('3. unsaved-changes warning on forms appears on Back when dirty, not when clean', () {
    testWidgets('review form: clean Back is silent; dirty Back asks, Stay keeps the input, Leave closes', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false, orders: FakeOrdersApi([completedOrder('c1')]));
      await _tabTo(t, 'tab-requests');
      await tapKey(t, 'orders-tab-completed');
      await tapKey(t, 'order-rate-c1');
      expect(find.byKey(const Key('review-screen')), findsOneWidget);
      expect(await systemBack(t), isFalse); // clean: leaves silently
      expect(find.byKey(const Key('unsaved-dialog')), findsNothing);
      expect(find.byKey(const Key('review-screen')), findsNothing);
      expect(find.byKey(const Key('orders-title')), findsOneWidget);

      await tapKey(t, 'order-rate-c1');
      await t.tap(star(4));
      await t.pump();
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
      await t.tap(find.byKey(const Key('unsaved-stay')));
      await pause(t);
      expect(find.byKey(const Key('review-screen')), findsOneWidget);
      expect(find.byKey(const Key('rating-text')), findsOneWidget);
      expect(await systemBack(t), isFalse);
      await t.tap(find.byKey(const Key('unsaved-leave')));
      await pause(t);
      expect(find.byKey(const Key('review-screen')), findsNothing);
      expect(find.byKey(const Key('orders-title')), findsOneWidget);
    });

    testWidgets('dispute form: clean Back is silent; typed description makes Back ask', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false, orders: FakeOrdersApi([completedOrder('c1')]));
      await _openOrderForm(t, button: 'history-dispute');
      expect(find.byKey(const Key('fb-description')), findsOneWidget);
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('unsaved-dialog')), findsNothing);
      expect(find.byKey(const Key('fb-description')), findsNothing);
      expect(find.byKey(const Key('order-history')), findsOneWidget);

      await tapKey(t, 'history-dispute');
      await t.enterText(find.byKey(const Key('fb-description')), 'Смеситель протекает');
      await t.pump();
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
      await t.tap(find.byKey(const Key('unsaved-stay')));
      await pause(t);
      expect(find.text('Смеситель протекает'), findsOneWidget);
      expect(await systemBack(t), isFalse);
      await t.tap(find.byKey(const Key('unsaved-leave')));
      await pause(t);
      expect(find.byKey(const Key('fb-description')), findsNothing);
      expect(find.byKey(const Key('order-history')), findsOneWidget);
    });

    testWidgets('profile edit: unchanged name closes silently; a changed name asks first', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await _tabTo(t, 'tab-profile');
      await tapKey(t, 'profile-card');
      expect(find.byKey(const Key('edit-profile')), findsOneWidget);
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('unsaved-dialog')), findsNothing);
      expect(find.byKey(const Key('edit-profile')), findsNothing);

      await tapKey(t, 'profile-card');
      await t.enterText(find.byKey(const Key('profile-name')), 'Ануар');
      await t.pump();
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
      await t.tap(find.byKey(const Key('unsaved-leave')));
      await pause(t);
      expect(find.byKey(const Key('edit-profile')), findsNothing);
    });

    testWidgets('checkout draft: deliberately NOT guarded - Back inside the flow keeps the draft and shows no dialog', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await openCatalogTab(t);
      await t.tap(find.byKey(const Key('catalog-filter-k1')));
      await pause(t);
      await tapKey(t, 'service-el');
      await tapKey(t, 'order-button');
      await tapKey(t, 'checkout-description-row');
      await t.enterText(find.byKey(const Key('checkout-description')).first, 'Черновик');
      await t.pump();
      expect(await systemBack(t), isFalse);
      expect(find.textContaining('Черновик'), findsOneWidget);
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('unsaved-dialog')), findsNothing);
      expect(find.byKey(const Key('service-details')), findsOneWidget);
    });
  });

  group('4. post-auth return resumes the protected action', () {
    testWidgets('guest favourite: sign-in is asked, and after sign-in the same catalog (query kept) is shown', (t) async {
      final h = await bootGuest(t);
      await openCatalogTab(t);
      await t.enterText(find.byKey(const Key('catalog-search')), 'Электр');
      await pause(t);
      await tapKey(t, 'catalog-favorite-el');
      expect(find.byKey(const Key('auth-guard-reason')), findsOneWidget);
      await t.tap(find.byKey(const Key('auth-guard-login')));
      await pause(t);
      expect(find.byKey(const Key('phone-field')), findsOneWidget);
      await nativeSignIn(t);
      await pause(t);
      expect(h.controller.phase, SignInPhase.signedIn);
      expect(find.byKey(const Key('phone-field')), findsNothing);
      expect(find.byKey(const Key('catalog')), findsOneWidget);
      expect((t.widget(find.byKey(const Key('catalog-search'))) as TextField).controller!.text, 'Электр');
      // the interrupted action itself was resumed: the heart is now filled
      expect(find.descendant(of: find.byKey(const Key('catalog-favorite-el')), matching: find.byIcon(Icons.favorite_rounded)), findsOneWidget);
    });

    testWidgets('guest orders tab: leaving the sign-in returns to the invitation and nothing is resumed', (t) async {
      final h = await bootGuest(t);
      await _tabTo(t, 'tab-requests');
      await t.tap(find.byKey(const Key('guest-orders-login')));
      await pause(t);
      expect(await systemBack(t), isFalse);
      expect(h.controller.phase, isNot(SignInPhase.signedIn));
      expect(find.byKey(const Key('phone-field')), findsNothing);
      expect(find.byKey(const Key('guest-orders')), findsOneWidget);
    });
  });

  group('5. no duplicate or cyclic screens', () {
    testWidgets('a repeated tap on the same entry opens one screen: one Back returns to the origin', (t) async {
      final b = FakeBackend(services: [electrician]);
      await signedIn(t, b, openServices: false, orders: FakeOrdersApi([completedOrder('c1')]));
      await openCatalogTab(t);
      await t.tap(find.byKey(const Key('catalog-filter-k1')));
      await pause(t);

      // same frame (the second tap lands before the first route is laid out)
      await t.ensureVisible(find.byKey(const Key('service-el')));
      await t.tap(find.byKey(const Key('service-el')));
      await t.tap(find.byKey(const Key('service-el')), warnIfMissed: false); // the second tap lands on the route that is already opening
      await pause(t);
      expect(find.byKey(const Key('service-details')), findsOneWidget);
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('service-details')), findsNothing);
      expect(find.byKey(const Key('catalog')), findsOneWidget);

      await t.tap(find.byKey(const Key('catalog-favorites-open')));
      await t.tap(find.byKey(const Key('catalog-favorites-open')), warnIfMissed: false);
      await pause(t);
      expect(find.byKey(const Key('favorites-screen')), findsOneWidget);
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('favorites-screen')), findsNothing);
      expect(find.byKey(const Key('catalog')), findsOneWidget);

      await _tabTo(t, 'tab-requests');
      await tapKey(t, 'orders-tab-completed');
      await t.tap(find.byKey(const Key('order-card-c1')));
      await t.tap(find.byKey(const Key('order-card-c1')), warnIfMissed: false);
      await pause(t);
      expect(find.byKey(const Key('order-history')), findsOneWidget);
      expect(await systemBack(t), isFalse);
      expect(find.byKey(const Key('order-history')), findsNothing);
      expect(find.byKey(const Key('orders-title')), findsOneWidget);
    });

    testWidgets('checkout -> placed -> order -> Back does not re-enter checkout', (t) async {
      final b = FakeBackend(services: [electrician]);
      await signedIn(t, b);
      Future<void> step(String k) async {
        await t.ensureVisible(find.byKey(Key(k)));
        await t.pumpAndSettle();
        await t.tap(find.byKey(Key(k)));
        await pause(t);
      }

      await step('service-el');
      await step('order-button');
      await step('checkout-time');
      await step('slot-14:00');
      await step('checkout-address-row');
      await step('checkout-address-field');
      await t.enterText(find.byKey(const Key('address-search')), 'ул. Абая 1');
      await t.pump(const Duration(milliseconds: 600));
      await step('use-manual');
      await step('checkout-next');
      await step('checkout-next'); // create the order
      expect(find.byKey(const Key('checkout-details')), findsNothing);
      await step('checkout-next'); // "Отслеживать заказ"
      expect(find.byKey(const Key('order-history')), findsOneWidget);
      expect(await systemBack(t), isFalse);
      for (final k in ['checkout-details', 'checkout-address', 'checkout-description']) {
        expect(find.byKey(Key(k)), findsNothing, reason: '$k must not be re-entered by Back');
      }
    });
  });
}
