import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/shell/city_api.dart';
import 'package:zangar_client/shell/city_picker_screen.dart';
import 'package:zangar_design/zangar_design.dart';

class _FakeCitiesApi implements CitiesApi {
  _FakeCitiesApi(this.items);

  final List<CityOption> items;
  String? setSlug;
  String? langSeen;
  int loadCalls = 0;
  bool failFirstLoad = false;
  bool failSet = false;

  @override
  Future<List<CityOption>> cities(String lang) async {
    loadCalls++;
    langSeen = lang;
    if (failFirstLoad && loadCalls == 1) throw StateError('no connection');
    return items;
  }

  @override
  Future<void> setCity(String slug) async {
    if (failSet) throw StateError('cannot save');
    setSlug = slug;
  }
}

const _cities = [
  CityOption(slug: 'almaty', name: 'Алматы'),
  CityOption(slug: 'astana', name: 'Астана'),
  CityOption(slug: 'shymkent', name: 'Шымкент'),
];

Future<void> _pump(WidgetTester t, _FakeCitiesApi api) async {
  t.view.physicalSize = const Size(800, 1800);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: CityPickerScreen(api: api, lang: 'ru', currentSlug: 'almaty'),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('grid renders the server cities, search filters, tap saves and pops', (t) async {
    final api = _FakeCitiesApi(_cities);
    await _pump(t, api);

    expect(api.langSeen, 'ru');
    expect(find.text('Алматы'), findsWidgets); // current-city card + grid tile
    expect(find.text('Астана'), findsOneWidget);

    await t.enterText(find.byKey(const Key('city-search')), 'аста');
    await t.pumpAndSettle();
    expect(find.text('Астана'), findsOneWidget);
    expect(find.text('Алматы'), findsOneWidget); // only the current-city card remains

    await t.tap(find.byKey(const ValueKey('city-astana')));
    await t.pumpAndSettle();
    expect(api.setSlug, isNull); // selection only; Continue saves (ref 30 flow)
    expect(find.byType(CityPickerScreen), findsOneWidget);
    await t.tap(find.byKey(const Key('city-continue')));
    await t.pumpAndSettle();
    expect(api.setSlug, 'astana');
    expect(find.byType(CityPickerScreen), findsNothing);
  });

  testWidgets('load failure shows a retry that then renders the cities', (t) async {
    final api = _FakeCitiesApi(_cities)..failFirstLoad = true;
    await _pump(t, api);

    expect(find.byKey(const Key('city-retry')), findsOneWidget);
    await t.tap(find.byKey(const Key('city-retry')));
    await t.pumpAndSettle();
    expect(find.text('Алматы'), findsWidgets); // current-city card + grid tile
  });

  testWidgets('a failed save stays on the screen and shows the error', (t) async {
    final api = _FakeCitiesApi(_cities)..failSet = true;
    await _pump(t, api);

    await t.tap(find.byKey(const ValueKey('city-astana')));
    await t.tap(find.byKey(const Key('city-continue')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('city-set-error')), findsOneWidget);
    expect(find.byType(CityPickerScreen), findsOneWidget);
  });
}
