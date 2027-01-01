import 'package:zangar_control/disputes/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/account/account_security_api.dart';
import 'package:zangar_control/catalog/catalog_api.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_shell.dart';
import 'package:zangar_design/zangar_design.dart';

import 'onboarding_test.dart' show FakePartners;
import 'orders_test.dart' show FakeOrders;
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi;

class FakeAccountSecurity implements AccountSecurityApi {
  final calls = <String>[];
  var sessionItems = <AccountSession>[
    AccountSession(id: 's-cur', ipAddress: '10.0.0.1', startedAt: DateTime(2026, 12, 15, 9), current: true),
    AccountSession(id: 's-old', ipAddress: '10.0.0.2', startedAt: DateTime(2026, 12, 10, 9), lastAccessAt: DateTime(2026, 12, 14, 18)),
  ];
  var credentialItems = <AccountCredential>[
    AccountCredential(id: 'c-pass', type: 'password', label: 'Пароль', createdAt: DateTime(2026, 1, 1)),
    AccountCredential(id: 'c-totp', type: 'otp', label: 'TOTP', createdAt: DateTime(2026, 2, 1)),
  ];

  @override
  Future<List<AccountSession>> sessions() async => List.of(sessionItems);

  @override
  Future<void> revokeSession(String id) async {
    calls.add('revoke:$id');
    sessionItems = sessionItems.where((sn) => sn.id != id).toList();
  }

  @override
  Future<void> revokeOtherSessions() async {
    calls.add('revokeOthers');
    sessionItems = sessionItems.where((sn) => sn.current).toList();
  }

  @override
  Future<List<AccountCredential>> credentials() async => List.of(credentialItems);

  bool staleSignIn = false;

  @override
  Future<void> deleteCredential(String id) async {
    calls.add('delCred:$id');
    if (staleSignIn) throw const ControlApiException(409, 'reauth_required');
    credentialItems = credentialItems.where((c) => c.id != id).toList();
  }
}

class FakeCatalog implements CatalogApi {
  final calls = <String>[];
  var cats = [const Category(id: 'c1', titleRu: 'Электрика', titleKk: 'Электрика', titleEn: 'Electrical', sortOrder: 10, active: true)];
  var items = [
    CatalogService(id: 's1', title: 'Электрик', partnerName: 'Мастер ТОО', city: 'almaty', priceFrom: 12000, active: true, categoryId: 'c1', createdAt: DateTime(2026, 1, 15, 12, 40)),
    CatalogService(id: 's2', title: 'Покраска стен', partnerName: 'Мастер ТОО', city: 'almaty', priceFrom: 2000, active: false, categoryId: 'c1', createdAt: DateTime(2026, 1, 12, 10, 15)),
  ];

  @override
  Future<List<Category>> categories() async => List.of(cats);

  final savedCities = <CityAdminRow>[];

  @override
  Future<CityAdminRow> saveCity(CityAdminRow city) async {
    savedCities.add(city);
    return city;
  }

  @override
  Future<List<CityAdminRow>> adminCities() async => const [
        CityAdminRow(
          slug: 'almaty',
          nameRu: 'Алматы',
          nameKk: 'Алматы',
          nameEn: 'Almaty',
          centerLat: 43.2389,
          centerLon: 76.8897,
          south: 43.12,
          west: 76.72,
          north: 43.42,
          east: 77.17,
        ),
        CityAdminRow(slug: 'astana', nameRu: 'Астана', nameKk: 'Астана', nameEn: 'Astana', active: false),
      ];

  @override
  Future<List<CityRow>> cities(String lang) async => const [
        CityRow(slug: 'almaty', name: 'Алматы'),
        CityRow(slug: 'astana', name: 'Астана'),
      ];

  @override
  Future<Category> saveCategory({String? id, required String titleRu, required String titleKk, required String titleEn, required int sortOrder, required bool active}) async {
    calls.add('save:${id ?? 'new'}:$titleRu:$active');
    final c = Category(id: id ?? 'c2', titleRu: titleRu, titleKk: titleKk, titleEn: titleEn, sortOrder: sortOrder, active: active);
    cats = [...cats.where((x) => x.id != c.id), c];
    return c;
  }

  @override
  Future<List<CatalogService>> services() async => List.of(items);

  @override
  Future<List<CatalogService>> setServiceActive(String id, bool active) async {
    calls.add('active:$id:$active');
    items = [for (final x in items) CatalogService(id: x.id, title: x.title, partnerName: x.partnerName, city: x.city, priceFrom: x.priceFrom, active: x.id == id ? active : x.active, categoryId: x.categoryId, featured: x.featured, createdAt: x.createdAt)];
    return items;
  }

  @override
  Future<List<CatalogService>> setServiceFeatured(String id, bool featured) async {
    calls.add('featured:$id:$featured');
    items = [for (final x in items) CatalogService(id: x.id, title: x.title, partnerName: x.partnerName, city: x.city, priceFrom: x.priceFrom, active: x.active, categoryId: x.categoryId, featured: x.id == id ? featured : x.featured, createdAt: x.createdAt)];
    return items;
  }

  @override
  Future<List<ClientRow>> clients() async => [ClientRow(subject: 'u1', displayName: 'Айдана', orders: 3, lastOrderAt: DateTime(2026, 12, 7))];
}

void main() {
  testWidgets('directory: services switch, category add/edit, clients without contact data', (t) async {
    t.view.physicalSize = const Size(800, 1600);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    final cat = FakeCatalog();
    final security = FakeAccountSecurity();
    await t.pumpWidget(MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: ControlShell(api: FakeApi([]), partners: FakePartners(), support: FakeSupport(), catalog: cat, orders: FakeOrders(), accountSecurity: security, settings: AppSettings(), onSignOut: () {}),
    ));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tab-more')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('tab-catalog')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tab-catalog')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('service-s1')), findsOneWidget);
    expect(find.textContaining('12 000'), findsWidgets);

    // Service card dialog (slot 056): facts from the list row.
    await t.tap(find.byKey(const Key('service-s1')));
    await t.pumpAndSettle();
    expect(find.text('Об услуге'), findsOneWidget);
    await t.tap(find.text('Закрыть'));
    await t.pumpAndSettle();

    // Search narrows the services list; reset restores it.
    await t.enterText(find.byKey(const Key('cat-search')), 'отсутствует');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('service-s1')), findsNothing);
    expect(find.byKey(const Key('cat-services-empty')), findsOneWidget);
    await t.tap(find.byKey(const Key('cat-reset')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('service-s1')), findsOneWidget);

    await t.tap(find.byKey(const Key('service-featured-s1')));
    await t.pumpAndSettle();
    expect(cat.calls, ['featured:s1:true']);

    await t.tap(find.byKey(const Key('service-switch-s1')));
    await t.pumpAndSettle();
    expect(cat.calls, ['featured:s1:true', 'active:s1:false']);
    expect(t.widget<Switch>(find.byKey(const Key('service-switch-s1'))).value, false);

    await t.tap(find.byKey(const Key('cat-seg-categories')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('category-c1')), findsOneWidget);
    await t.tap(find.byKey(const Key('category-add')));
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(find.byKey(const Key('cat-save'))).onPressed, isNull);
    await t.enterText(find.byKey(const Key('cat-ru')), 'Окна');
    await t.enterText(find.byKey(const Key('cat-kk')), 'Терезе');
    await t.enterText(find.byKey(const Key('cat-en')), 'Windows');
    await t.pump();
    await t.enterText(find.byKey(const Key('cat-sort')), '10001');
    await t.pump();
    expect(t.widget<FilledButton>(find.byKey(const Key('cat-save'))).onPressed, isNull);
    await t.enterText(find.byKey(const Key('cat-sort')), '23');
    await t.ensureVisible(find.byKey(const Key('cat-save')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('cat-save')));
    await t.pumpAndSettle();
    expect(cat.calls.last, 'save:new:Окна:true');
    expect(find.byKey(const Key('category-c2')), findsOneWidget);

    // Cities availability (slot 059): dictionary city with live counts.
    await t.tap(find.byKey(const Key('cat-seg-cities')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('cat-city-almaty')), findsOneWidget);
    expect(find.textContaining('Партнёров: 1'), findsOneWidget);

    // Clients is in the «Ещё» menu (Figma 127:253928).
    await t.tap(find.byKey(const Key('tab-more')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tab-clients')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('client-u1')), findsOneWidget);

    // Settings: cities dictionary from the public endpoint (slot 114).
    await t.tap(find.byKey(const Key('tab-more')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('tab-settings')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tab-settings')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('set-city-almaty')), 100, scrollable: find.descendant(of: find.byKey(const Key('profile')), matching: find.byType(Scrollable)).first);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('set-city-almaty')), findsOneWidget);
    for (var i = 0; i < 6 && find.byKey(const Key('set-system-card')).evaluate().isEmpty; i++) {
      await t.drag(find.byKey(const Key('profile')), const Offset(0, -320));
      await t.pumpAndSettle();
    }
    expect(find.byKey(const Key('set-system-card')), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('set-blocked-note')), 100, scrollable: find.descendant(of: find.byKey(const Key('profile')), matching: find.byType(Scrollable)).first);
    expect(find.byKey(const Key('set-blocked-note')), findsOneWidget);

    // Security is its own section of Control Design V2.
    await t.tap(find.byKey(const Key('tab-more')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('tab-security')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tab-security')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sec-session-s-cur')), findsOneWidget);
    expect(find.byKey(const Key('sec-revoke-s-old')), findsOneWidget);
    expect(find.byKey(const Key('sec-cred-del-c-pass')), findsNothing);

    // A stale sign-in: the server refuses and the operator is told why.
    security.staleSignIn = true;
    await t.ensureVisible(find.byKey(const Key('sec-cred-del-c-totp')));
    await t.tap(find.byKey(const Key('sec-cred-del-c-totp')));
    await t.pumpAndSettle();
    // Removing a sign-in method takes a second tap; cancelling calls nothing.
    await t.tap(find.text('Отмена'));
    await t.pumpAndSettle();
    expect(find.textContaining('войдите снова'), findsNothing);
    await t.tap(find.byKey(const Key('sec-cred-del-c-totp')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('sec-confirm')));
    await t.pumpAndSettle();
    expect(find.textContaining('войдите снова'), findsOneWidget);
    expect(find.byKey(const Key('sec-cred-del-c-totp')), findsOneWidget);
  });
}
