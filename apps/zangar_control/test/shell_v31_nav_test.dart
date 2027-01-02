import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/partners/partners_api.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_shell.dart';
import 'package:zangar_design/zangar_design.dart';

import 'catalog_test.dart' show FakeCatalog;
import 'onboarding_test.dart' show FakePartners;
import 'support/admin_fakes.dart';
import 'support/notice_fakes.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi, dispute;

class _People extends FakePartners {
  _People() {
    partnerItems = [const Partner(id: 'p1', name: 'Мастер ТОО')];
  }

  @override
  Future<List<GlobalSpecialist>> controlSpecialists() async => const [
    GlobalSpecialist(id: 'g1', name: 'Ерлан Сеитов', partnerId: 'p1', partnerName: 'Мастер ТОО'),
  ];
}

/// Phone shell of the V3.1 frames (127:245682 and the screens its tabs open).
Future<void> _shell(WidgetTester t, {Set<String>? perms}) async {
  await setView(t, const Size(390, 844));
  final access = makeAccess(admin: perms == null ? FakeAdmin() : FakeAdmin(perms: perms));
  await access.load();
  await t.pumpWidget(
    AccessScope(
      access: access,
      child: MaterialApp(
        theme: zangarLightTheme(),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ControlShell(
          api: FakeApi([dispute()]),
          partners: _People(),
          support: FakeSupport(),
          catalog: FakeCatalog(),
          orders: FakeNoticeOrders(),
          access: access,
          settings: AppSettings(),
          onSignOut: () {},
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

Future<void> _search(WidgetTester t, String query) async {
  await t.enterText(find.byType(TextField), query);
  await t.pump(const Duration(milliseconds: 400));
  await t.pumpAndSettle();
}

Future<void> _back(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await t.pumpAndSettle();
}

String _title(WidgetTester t) => t.widget<Text>(find.byKey(const Key('shell-title'))).data!;

void main() {
  testWidgets('Today has a title, the date and a bell with the unread dot, and no menu or theme button', (t) async {
    await _shell(t);
    expect(_title(t), 'Сегодня');
    expect(
      find.descendant(of: find.byType(AppBar), matching: find.textContaining(RegExp(r'20\d\d'))),
      findsOneWidget,
    );
    expect(find.byType(DrawerButton), findsNothing);
    expect(find.byKey(const Key('theme-toggle-compact')), findsNothing);
    final bell = find.descendant(of: find.byKey(const Key('header-bell')), matching: find.byType(ZV31IconButton));
    expect(t.widget<ZV31IconButton>(bell).badge, isTrue);
    // The indicators moved to their own section.
    expect(find.byKey(const Key('period-chips')), findsNothing);
    await _tap(t, 'tab-more');
    await _tap(t, 'tab-indicators');
    expect(_title(t), 'Показатели');
    expect(find.byKey(const Key('period-chips')), findsOneWidget);
    expect(find.byKey(const Key('overview-refresh')), findsOneWidget);
  });

  testWidgets('the tabs open the queue, the orders and the search, each with its title', (t) async {
    await _shell(t);
    await _tap(t, 'tab-queues');
    expect(_title(t), 'Проблемные');
    expect(find.byKey(const Key('section-problems')), findsOneWidget);
    // The problem queue offers no status tabs that would leave it.
    expect(find.byKey(const Key('seg-all')), findsNothing);
    await _tap(t, 'tab-orders');
    expect(_title(t), 'Заказы');
    expect(find.byKey(const Key('seg-all')), findsOneWidget);
    await _tap(t, 'tab-search');
    expect(_title(t), 'Поиск');
  });

  testWidgets('search opens an order, a client, a company and a specialist', (t) async {
    await _shell(t);
    await _tap(t, 'tab-search');
    await _search(t, 'Электрик');
    await _tap(t, 'search-order-o1');
    expect(find.byKey(const Key('search-order-o1')), findsNothing);
    // The card keeps the bottom tabs and brings its own bar (frames of the phone cards).
    expect(find.byKey(const Key('tab-search')), findsOneWidget);
    expect(find.byKey(const Key('shell-title')), findsNothing);
    await _back(t);

    await _search(t, 'Айдана');
    await _tap(t, 'search-client-u1');
    expect(find.byKey(const Key('client-block')), findsOneWidget);
    await _back(t);

    final partner = (await _People().partners()).first;
    await _search(t, partner.name);
    await _tap(t, 'search-company-${partner.id}');
    expect(find.byKey(Key('search-company-${partner.id}')), findsNothing);
    await _back(t);

    final person = (await _People().controlSpecialists()).first;
    await _search(t, person.name);
    await _tap(t, 'search-specialist-${person.id}');
    expect(find.byKey(Key('search-specialist-${person.id}')), findsNothing);
    await _tap(t, 'tab-search');
    expect(find.byKey(Key('search-specialist-${person.id}')), findsOneWidget);
    expect(find.byKey(const Key('shell-title')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('without the order right there is no queue or order tab and search reads clients only', (t) async {
    await _shell(t, perms: {Perm.clientsRead});
    expect(find.byKey(const Key('tab-queues')), findsNothing);
    expect(find.byKey(const Key('tab-orders')), findsNothing);
    await _tap(t, 'tab-more');
    expect(find.byKey(const Key('tab-problems')), findsNothing);
    expect(find.byKey(const Key('tab-indicators')), findsNothing);
    await t.tapAt(const Offset(380, 400));
    await t.pumpAndSettle();
    await _tap(t, 'tab-search');
    await _search(t, 'Айдана');
    expect(find.byKey(const Key('search-client-u1')), findsOneWidget);
    expect(find.text('Заказы'), findsNothing);
    expect(find.text('Компании и специалисты'), findsNothing);
  });
}
