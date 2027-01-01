import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/account/account_widgets.dart';
import 'package:zangar_client/booking/models.dart' show BookingStatus;
import 'package:zangar_client/favorites/favorites_screen.dart';
import 'package:zangar_client/favorites/favorites_tabs.dart';
import 'package:zangar_client/home/home_row.dart';
import 'package:zangar_client/orders/order_hub.dart';
import 'package:zangar_client/orders/orders_models.dart';
import 'package:zangar_client/orders/orders_widgets.dart';
import 'package:zangar_client/orders/work_report.dart';
import 'package:zangar_client/security/security_api.dart';
import 'package:zangar_client/security/security_screen.dart';
import 'package:zangar_client/shell/support_center.dart';
import 'package:zangar_client/shell/v31_nav_bar.dart';
import 'package:zangar_client/ui/client_theme.dart';
import 'package:zangar_client/ui/sms_code_field.dart';
import 'package:zangar_client/ui/strings.dart';
import 'package:zangar_client/verticals/vertical_module.dart';

import 'beauty_test.dart' show tapKey;
import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'favorites_test.dart' show FakeFavoritesApi, service;
import 'orders_fakes.dart';
import 'security_test.dart' show FakeSecurityApi;
import 'support_test.dart' show FakeSupport;

/// Rows that put two texts side by side, on a 320 dp phone with large text: nothing is squeezed into a column
/// narrower than a word (which breaks the word without any overflow error).
Future<void> pump(WidgetTester t, Widget home, {String lang = 'kk', double scale = 2}) async {
  t.view.physicalSize = const Size(320, 900) * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(
    MaterialApp(
      theme: clientTheme(Brightness.light),
      darkTheme: clientTheme(Brightness.dark),
      locale: Locale(lang),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  );
  await t.pumpAndSettle();
}

/// [side] starts under [title] instead of next to it.
void expectBelow(WidgetTester t, Finder side, Finder title) =>
    expect(t.getTopLeft(side).dy, greaterThanOrEqualTo(t.getBottomLeft(title).dy));

void expectBeside(WidgetTester t, Finder side, Finder title) =>
    expect(t.getTopLeft(side).dx, greaterThanOrEqualTo(t.getTopRight(title).dx));

void main() {
  group('a trailing action moves under the title', () {
    Widget row() => Scaffold(
      body: HomeRow(leading: const SizedBox(width: 40), title: 'Замена смесителя', trailing: 'Тапсырыс беру', onTap: () {}),
    );

    testWidgets('home: order again', (t) async {
      await pump(t, row());
      expectBelow(t, find.text('Тапсырыс беру'), find.text('Замена смесителя'));
    });

    testWidgets('and stays beside it while the words fit', (t) async {
      await pump(t, Scaffold(body: HomeRow(leading: const SizedBox(width: 40), title: 'Кран', trailing: 'Беру', onTap: () {})), scale: 1);
      expectBeside(t, find.text('Беру'), find.text('Кран'));
    });

    testWidgets('favourites: remove', (t) async {
      await pump(t, FavoritesScreen(api: FakeFavoritesApi([service('a', 'Монтаж освещения')])));
      expectBelow(t, find.byKey(const Key('favorite-remove-a')), find.text('Монтаж освещения'));
    });

    testWidgets('security: end a session', (t) async {
      final api = FakeSecurityApi()..sessionList = const [SecuritySession(id: 's2', clients: [], current: false)];
      await pump(t, SecurityScreen(api: api, section: SecuritySection.devices));
      expectBelow(t, find.byKey(const Key('security-terminate-s2')), find.text('Басқа құрылғы'));
    });

    testWidgets('order history: the state of a work stage', (t) async {
      final orders = FakeOrdersApi([])..report = const WorkReport(stages: [WorkStage(title: 'Замена смесителя', status: 'in_progress')]);
      await pump(t, Scaffold(body: WorkReportSection(orderId: 'h1', api: orders, revision: 0)));
      expectBelow(t, find.text('Орындалуда'), find.text('Замена смесителя'));
    });

    testWidgets('order history: service and price', (t) async {
      await pump(t, Scaffold(body: SingleChildScrollView(child: OrderFactsCard(order: _order()))), lang: 'en');
      expectBelow(t, find.text('Установка водонагревателя'), find.text('Service'));
    });
  });

  group('segments stand one above another', () {
    testWidgets('orders', (t) async {
      await pump(t, Scaffold(body: OrdersTabs(current: OrdersTab.active, counts: const OrderCounts(1, 0, 0), onSelected: (_) {})));
      final tabs = [for (final tab in OrdersTab.values) t.getRect(find.byKey(Key('orders-tab-${tab.name}')))];
      expect(tabs[1].top, greaterThanOrEqualTo(tabs[0].bottom));
      expect(tabs[2].top, greaterThanOrEqualTo(tabs[1].bottom));
    });

    testWidgets('favourites', (t) async {
      final registry = VerticalRegistry([_Salons()]);
      await pump(t, Scaffold(body: FavoritesTabs(registry: registry, homeLabel: 'Қызметтер', selected: null, onSelected: (_) {})));
      expectBelow(t, find.byKey(const Key('favorites-tab-beauty')), find.byKey(const Key('favorites-tab-services')));
    });

    testWidgets('my appeals', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false, support: SupportCenter(remote: FakeSupport()), size: const Size(320, 900), textScale: 2, lang: 'kk');
      await t.tap(find.byKey(const Key('tab-profile')));
      await pause(t);
      await tapKey(t, 'menu-support');
      await tapKey(t, 'support-appeals');
      expectBelow(t, find.byKey(const Key('appeals-filter-closed')), find.byKey(const Key('appeals-filter-open')));
    });
  });

  testWidgets('at the normal size the orders row stays and the long word shrinks', (t) async {
    await pump(t, Scaffold(body: OrdersTabs(current: OrdersTab.active, counts: const OrderCounts(1, 0, 0), onSelected: (_) {})), scale: 1);
    final done = find.text('Орындалған');
    expect(t.getSize(done).height, t.getSize(find.text('Белсенді')).height);
    expectBeside(t, find.byKey(const Key('orders-tab-completed')), find.byKey(const Key('orders-tab-active')));
  });

  testWidgets('a navigation label shrinks instead of breaking in the middle', (t) async {
    await pump(
      t,
      Scaffold(
        bottomNavigationBar: ClientNavBar(
          items: const [
            ClientNavItem(key: Key('n0'), icon: Icons.home, label: 'Басты'),
            ClientNavItem(key: Key('n1'), icon: Icons.grid_view, label: 'Қызметтер'),
            ClientNavItem(key: Key('n2'), icon: Icons.list, label: 'Тапсырыстар'),
            ClientNavItem(key: Key('n3'), icon: Icons.person, label: 'Профиль'),
          ],
          index: 0,
          onSelected: (_) {},
        ),
      ),
      scale: 1,
    );
    // One line: as tall as the shortest label, or lower where it was shrunk.
    expect(t.getSize(find.text('Тапсырыстар')).height, t.getSize(find.text('Басты')).height);
  });

  testWidgets('the code error is shown in full', (t) async {
    final controller = TextEditingController();
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    const error = 'Код қате. Қайта енгізіңіз.';
    await pump(
      t,
      Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: SmsCodeField(controller: controller, focusNode: focus, length: 6, label: 'SMS', error: error, enabled: true, onSubmitted: (_) {}),
        ),
      ),
    );
    final paragraph = t.renderObject<RenderParagraph>(find.text(error));
    expect(paragraph.didExceedMaxLines, isFalse);
  });

  testWidgets('a dialog follows a theme change made while it is open', (t) async {
    await pump(
      t,
      AccountTheme(
        builder: (context) => TextButton(
          onPressed: () => showDialog<void>(context: context, builder: (_) => const Dialog(child: Text('dialog'))),
          child: const Text('open'),
        ),
      ),
      scale: 1,
    );
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await t.pumpAndSettle();
    expect(Theme.of(t.element(find.text('dialog'))).brightness, Brightness.dark);
  });
}

/// Only what the favourites control reads of a direction.
class _Salons extends ChangeNotifier implements VerticalModule {
  @override
  String get code => 'beauty';
  @override
  String favoritesLabel(Strings s) => 'Салондар';
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

OrderCardData _order() => OrderCardData(
  id: 'a1',
  orderNumber: 'Z-1',
  status: BookingStatus.inProgress,
  tab: OrdersTab.active,
  serviceId: 's1',
  serviceTitle: 'Установка водонагревателя',
  category: null,
  imageUrl: null,
  slot: DateTime(2026, 12, 7, 14),
  slotEnd: null,
  street: 'ул. Абая 1',
  apartment: '',
  priceType: 'from',
  priceFrom: 8000,
  finalPrice: null,
  completedAt: null,
  cancelledAt: null,
  cancelReason: null,
  masterName: null,
  review: null,
  stages: const [],
);
