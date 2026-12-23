import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/geo/geo_api.dart';
import 'package:zangar_control/ui/geo/zone_scheme.dart';
import 'package:zangar_control/ui/geography_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'catalog_test.dart' show FakeCatalog;

GeoZone _zone(String id, String name, {bool active = true}) => GeoZone(
  id: id,
  city: 'almaty',
  name: name,
  color: '#8B5CF6',
  active: active,
  allCategories: true,
  areaKm2: 42.6,
  polygon: const [GeoVertex(43.2, 76.8), GeoVertex(43.3, 76.8), GeoVertex(43.3, 76.95)],
  categoryIds: const [],
  districts: const [(districtId: 'd1', nameRu: 'Бостандыкский', partial: false)],
);

class FakeGeo implements GeoApi {
  final calls = <String>[];
  final queries = <Map<String, Object?>>[];
  Object? zonesError;
  Object? saveError;
  Map<String, Object?>? saved;
  final zoneItems = [_zone('z1', 'Алмалы'), _zone('z2', 'Наурызбай', active: false)];

  @override
  Future<GeoZonePage> zones({String? city, String? status, String query = '', int limit = 20, int offset = 0}) async {
    queries.add({'city': city, 'status': status, 'q': query, 'offset': offset, 'limit': limit});
    if (zonesError != null) throw zonesError!;
    final f = [for (final z in zoneItems) if ((status == null || (status == 'active') == z.active) && (query.isEmpty || z.name.contains(query))) z];
    return (total: f.length, active: 1, inactive: 1, items: f);
  }

  @override
  Future<GeoZone> zone(String id) async => zoneItems.firstWhere((z) => z.id == id);

  @override
  Future<GeoZone> saveZone(String? id, {required String city, required String name, required List<GeoVertex> polygon, String? color, bool? active, bool allCategories = true, List<String> categoryIds = const [], List<({String districtId, bool partial})> districts = const []}) async {
    if (saveError != null) throw saveError!;
    saved = {'id': id, 'city': city, 'name': name, 'points': polygon.length, 'color': color, 'active': active, 'all': allCategories, 'cats': categoryIds, 'districts': districts.map((d) => '${d.districtId}:${d.partial}').toList()};
    return _zone(id ?? 'new', name);
  }

  @override
  Future<List<GeoDistrict>> districts({String? city}) async => const [
    GeoDistrict(id: 'd1', city: 'almaty', nameRu: 'Бостандыкский', nameKk: 'Бостандық', nameEn: 'Bostandyk', active: true),
    GeoDistrict(id: 'd2', city: 'almaty', nameRu: 'Медеуский', nameKk: 'Медеу', nameEn: 'Medeu', active: true),
  ];

  @override
  Future<GeoCoverage> coverage({required String city, int days = 30, String query = '', bool? covered, int limit = 50, int offset = 0}) async {
    queries.add({'cov': city, 'days': days, 'covered': covered});
    return (
      districts: 2,
      services: 62,
      averageCoveragePercent: 92.4,
      specialists: 3428,
      companies: 621,
      total: 2,
      rows: [
        (districtId: 'd1', nameRu: 'Бостандыкский', active: true, coveragePercent: 94.1, partialOnly: false, services: 62, specialists: 586, companies: 100, orders: 4987),
        (districtId: 'd2', nameRu: 'Медеуский', active: false, coveragePercent: 0.0, partialOnly: true, services: 0, specialists: 0, companies: 0, orders: 0),
      ],
    );
  }
}

Future<void> _pump(WidgetTester t, FakeGeo geo, {Size size = const Size(1100, 1600)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: GeographyScreen(api: FakeCatalog(), geo: geo),
  ));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('geo-tab-1')));
  await t.pumpAndSettle();
}

void main() {
  test('polygon text parsing is strict', () {
    expect(parsePolygonText('43.2, 76.8\n43.3 76.9\n43.4;77')!.length, 3);
    expect(parsePolygonText('43.2, 76.8\nabc'), isNull);
    expect(parsePolygonText('91, 10'), isNull);
    expect(parseZoneColor('#8B5CF6'), isNotNull);
    expect(parseZoneColor('8B5CF6'), isNull);
  });

  testWidgets('zones: list from the server, status filter and honest map note', (t) async {
    final geo = FakeGeo();
    await _pump(t, geo);
    expect(find.byKey(const Key('gz-zone-z1')), findsOneWidget);
    expect(find.byKey(const Key('gz-scheme-note')), findsOneWidget);
    expect(geo.queries.first['city'], 'almaty'); // only active cities are offered
    await t.tap(find.byKey(const Key('gz-st-inactive')));
    await t.pumpAndSettle();
    expect(geo.queries.last['status'], 'inactive');
    expect(find.byKey(const Key('gz-zone-z1')), findsNothing);
    expect(find.byKey(const Key('gz-zone-z2')), findsOneWidget);
  });

  testWidgets('zones: failure shows Retry that reloads', (t) async {
    final geo = FakeGeo()..zonesError = const ControlApiException(500, 'x', null);
    await _pump(t, geo);
    expect(find.byKey(const Key('gz-error')), findsOneWidget);
    geo.zonesError = null;
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('gz-zone-z1')), findsOneWidget);
  });

  testWidgets('create zone: validation, then save sends coordinates, districts and categories', (t) async {
    final geo = FakeGeo();
    await _pump(t, geo);
    await t.tap(find.byKey(const Key('gz-create')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('gz-save')));
    await t.tap(find.byKey(const Key('gz-save')));
    await t.pumpAndSettle();
    expect(geo.saved, isNull);
    await t.enterText(find.byKey(const Key('gz-f-name')), 'Новая зона');
    await t.enterText(find.byKey(const Key('gz-f-polygon')), '43.2, 76.8\n43.3, 76.8\n43.3, 76.95');
    await t.ensureVisible(find.byKey(const Key('gz-d-d1')));
    await t.tap(find.byKey(const Key('gz-d-d1')));
    await t.pump();
    await t.tap(find.byKey(const Key('gz-dp-d1')));
    await t.pump();
    await t.ensureVisible(find.byKey(const Key('gz-save')));
    await t.tap(find.byKey(const Key('gz-save')));
    await t.pumpAndSettle();
    expect(geo.saved, {'id': null, 'city': 'almaty', 'name': 'Новая зона', 'points': 3, 'color': '#8B5CF6', 'active': true, 'all': true, 'cats': <String>[], 'districts': ['d1:true']});
  });

  testWidgets('edit zone: server error code is explained', (t) async {
    final geo = FakeGeo()..saveError = const ControlApiException(422, 'invalid_polygon', null);
    await _pump(t, geo);
    await t.tap(find.byKey(const Key('gz-zone-z1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('gz-area')), findsOneWidget);
    await t.enterText(find.byKey(const Key('gz-f-name')), 'Алмалы 2');
    await t.ensureVisible(find.byKey(const Key('gz-save')));
    await t.tap(find.byKey(const Key('gz-save')));
    await t.pumpAndSettle();
    expect(find.textContaining('Контур зоны некорректен'), findsOneWidget);
    // dirty form: Back asks
    await t.tap(find.byKey(const Key('gz-back')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
  });

  testWidgets('coverage: server KPIs and rows, no invented delta', (t) async {
    final geo = FakeGeo();
    await _pump(t, geo);
    await t.tap(find.byKey(const Key('geo-tab-2')));
    await t.pumpAndSettle();
    expect(find.text('92.4%'), findsOneWidget);
    expect(find.byKey(const Key('gc-pct-d1')), findsOneWidget);
    expect(find.byKey(const Key('gc-note')), findsOneWidget);
    await t.tap(find.byKey(const Key('gc-days-90')));
    await t.pumpAndSettle();
    expect(geo.queries.last['days'], 90);
    await t.tap(find.byKey(const Key('gc-cov-no')));
    await t.pumpAndSettle();
    expect(geo.queries.last['covered'], false);
  });

  testWidgets('compact zones view has no overflow', (t) async {
    await _pump(t, FakeGeo(), size: const Size(360, 780));
    expect(find.byKey(const Key('gz-zone-z1')), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
