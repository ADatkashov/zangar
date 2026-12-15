import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/catalog/catalog_api.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_shell.dart';
import 'package:zangar_design/zangar_design.dart';

import 'onboarding_test.dart' show FakePartners;
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi;

class FakeCatalog implements CatalogApi {
  final calls = <String>[];
  var cats = [const Category(id: 'c1', titleRu: 'Электрика', titleKk: 'Электрика', titleEn: 'Electrical', sortOrder: 10, active: true)];
  var items = [const CatalogService(id: 's1', title: 'Электрик', partnerName: 'Мастер ТОО', city: 'almaty', priceFrom: 5000, active: true, categoryId: 'c1')];

  @override
  Future<List<Category>> categories() async => List.of(cats);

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
    items = [for (final x in items) CatalogService(id: x.id, title: x.title, partnerName: x.partnerName, city: x.city, priceFrom: x.priceFrom, active: x.id == id ? active : x.active, categoryId: x.categoryId)];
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
    await t.pumpWidget(MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: ControlShell(api: FakeApi([]), partners: FakePartners(), support: FakeSupport(), catalog: cat, settings: AppSettings(), onSignOut: () {}),
    ));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tab-more')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('tab-catalog')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tab-catalog')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('dir-services')));
    await t.pumpAndSettle();
    expect(find.text('Мастер ТОО · almaty · 5000 ₸'), findsOneWidget);
    await t.tap(find.byKey(const Key('service-switch-s1')));
    await t.pumpAndSettle();
    expect(cat.calls, ['active:s1:false']);
    expect(t.widget<Switch>(find.byKey(const Key('service-switch-s1'))).value, false);

    await t.ensureVisible(find.byKey(const Key('dir-categories')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('dir-categories')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('category-c1')), findsOneWidget);
    await t.tap(find.byKey(const Key('category-add')));
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(find.byKey(const Key('cat-save'))).onPressed, isNull);
    await t.enterText(find.byKey(const Key('cat-ru')), 'Окна');
    await t.enterText(find.byKey(const Key('cat-kk')), 'Терезе');
    await t.enterText(find.byKey(const Key('cat-en')), 'Windows');
    await t.pump();
    await t.tap(find.byKey(const Key('cat-save')));
    await t.pumpAndSettle();
    expect(cat.calls.last, 'save:new:Окна:true');
    expect(find.byKey(const Key('category-c2')), findsOneWidget);

    await t.ensureVisible(find.byKey(const Key('dir-clients')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('dir-clients')));
    await t.pumpAndSettle();
    expect(find.text('Айдана'), findsOneWidget);
    expect(find.byKey(const Key('client-orders-u1')), findsOneWidget);
    expect(find.text('Последний заказ: 07.12.2026'), findsOneWidget);
  });
}
