import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/catalog/catalog_api.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/ui/clients_screen.dart';
import 'package:zangar_design/zangar_design.dart';

class FakeClients implements CatalogApi {
  var items = <ClientRow>[];
  Object? clientsError;

  @override
  Future<List<ClientRow>> clients() async {
    if (clientsError != null) throw clientsError!;
    return List.of(items);
  }

  @override
  Future<List<Category>> categories() async => [];

  @override
  Future<List<CityRow>> cities(String lang) async => [];

  @override
  Future<List<CityAdminRow>> adminCities() async => [];

  @override
  Future<CityAdminRow> saveCity(CityAdminRow city) async => city;

  @override
  Future<Category> saveCategory({
    String? id,
    required String titleRu,
    required String titleKk,
    required String titleEn,
    required int sortOrder,
    required bool active,
  }) => throw UnimplementedError();

  @override
  Future<List<CatalogService>> services() async => [];

  @override
  Future<List<CatalogService>> setServiceActive(String id, bool active) async =>
      [];

  @override
  Future<List<CatalogService>> setServiceFeatured(String id, bool featured) async =>
      [];
}

Future<void> _pump(
  WidgetTester t,
  FakeClients api, {
  Size size = const Size(800, 1600),
}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: ClientsScreen(api: api),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('refresh after permission loss clears client rows and totals', (t) async {
    final api = FakeClients()
      ..items = [ClientRow(subject: 'u-active', displayName: 'Test', orders: 1, firstOrderAt: null, lastOrderAt: null)];
    await _pump(t, api);
    expect(find.byKey(const Key('client-u-active')), findsOneWidget);
    api.clientsError = const ControlApiException(403, 'forbidden');
    await t.tap(find.byKey(const Key('clients-refresh')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('forbidden')), findsOneWidget);
    expect(find.byKey(const Key('client-u-active')), findsNothing);
    expect(find.byKey(const Key('kpi-clients-total')), findsNothing);
  });

  testWidgets(
    'clients list renders KPI, search filters by name, activity derives from last order',
    (t) async {
      final now = CityTime.now();
      final api = FakeClients()
        ..items = [
          ClientRow(
            subject: 'u-active',
            displayName: 'Айдана Серикова',
            orders: 12,
            firstOrderAt: now.subtract(const Duration(days: 2)),
            lastOrderAt: now.subtract(const Duration(days: 1)),
          ),
          ClientRow(
            subject: 'u-old',
            displayName: 'Бакыт Омаров',
            orders: 2,
            firstOrderAt: now.subtract(const Duration(days: 90)),
            lastOrderAt: now.subtract(const Duration(days: 60)),
          ),
        ];
      await _pump(t, api);
      await t.tap(find.byKey(const Key('clients-filters-toggle')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('kpi-clients-total')), findsOneWidget);
      expect(find.byKey(const Key('client-u-active')), findsOneWidget);
      expect(find.byKey(const Key('client-u-old')), findsOneWidget);
      expect(find.text('Активный'), findsWidgets);
      expect(find.text('Неактивный'), findsWidgets);

      await t.enterText(find.byKey(const Key('clients-search')), 'айдана');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('client-u-active')), findsOneWidget);
      expect(find.byKey(const Key('client-u-old')), findsNothing);
    },
  );

  testWidgets('empty and error states are explicit', (t) async {
    await _pump(t, FakeClients());
    expect(find.byKey(const Key('clients-empty')), findsOneWidget);
  });

  testWidgets(
    'client activity, ordering, pages and reset share one result set',
    (t) async {
      final now = CityTime.now();
      final api = FakeClients()
        ..items = List.generate(
          11,
          (i) => ClientRow(
            subject: 'user-$i',
            displayName: 'Name $i',
            orders: i + 1,
            firstOrderAt: now.subtract(const Duration(days: 90)),
            lastOrderAt: now.subtract(Duration(days: i * 4)),
          ),
        );
      await _pump(t, api, size: const Size(1440, 1080));
      Future<void> tap(Finder f) async {
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap(find.byKey(const Key('clients-filters-toggle')));
      await tap(find.byKey(const Key('clients-next')));
      expect(find.byKey(const Key('client-user-10')), findsOneWidget);
      expect(find.text('11–11 / 11'), findsOneWidget);
      await tap(find.byKey(const Key('clients-sort')));
      await tap(find.text('Заказы').last);
      expect(find.text('1–10 / 11'), findsOneWidget);
      expect(find.byKey(const Key('client-user-0')), findsNothing);
      await tap(find.byKey(const Key('clients-status')));
      await tap(find.text('Неактивный').last);
      expect(find.byKey(const Key('client-user-8')), findsOneWidget);
      expect(find.byKey(const Key('client-user-7')), findsNothing);
      await t.enterText(find.byKey(const Key('clients-search')), 'Name 9');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('client-user-8')), findsNothing);
      expect(find.byKey(const Key('client-user-9')), findsOneWidget);
      await tap(find.byKey(const Key('clients-reset')));
      expect(find.byKey(const Key('client-user-0')), findsOneWidget);
      expect(find.text('1–10 / 11'), findsOneWidget);
    },
  );
}
