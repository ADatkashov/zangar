import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/shell/navigator_store.dart';
import 'package:zangar_pro/ui/job_map_screen.dart';
import 'package:zangar_pro/ui/job_screen.dart';

import 'support/fake_jobs.dart';

/// External navigation from a job: the backend point goes to the navigator, the address never does.
class _Links implements MapLinks {
  final opened = <Uri>[];
  @override
  Future<bool> canOpen(Uri uri) async => uri.scheme == 'dgis';
  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return true;
  }
}

Job _job(JobStatus status, {double? latitude, double? longitude, String? customerName}) => Job(
  id: 'j1',
  status: status,
  serviceTitle: 'Электрик',
  slot: DateTime(2026, 12, 8, 10),
  street: 'Абая 10',
  apartment: '25',
  version: 1,
  latitude: latitude,
  longitude: longitude,
  customerName: customerName,
);

Future<_Links> _pump(WidgetTester t, Job job) async {
  t.view.physicalSize = const Size(400, 1400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final links = _Links();
  final launcher = MapsLauncher(links: links, platform: TargetPlatform.android, isWeb: false);
  await t.pumpWidget(
    MaterialApp(
      theme: proLightTheme(),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => MapsScope(launcher: launcher, child: child!),
      home: JobScreen(job: job, api: FakeApi([job])),
    ),
  );
  await t.pumpAndSettle();
  return links;
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

/// The «Маршрут» screen keeps animating, so it is pumped by time instead of being left to settle.
Future<void> _tapByTime(WidgetTester t, Finder target) async {
  await t.ensureVisible(target);
  await t.pump();
  await t.tap(target);
  await t.pump(const Duration(seconds: 1));
  await t.pump(const Duration(seconds: 1));
}

Future<void> _leaveRouteScreen(WidgetTester t) async {
  Navigator.of(t.element(find.byType(JobMapScreen))).pop();
  await t.pump(const Duration(seconds: 30)); // the route request's own timeout
  await t.pumpAndSettle();
}

void main() {
  for (final (status, routeKey) in [
    (JobStatus.accepted, 'job-directions'),
    (JobStatus.enRoute, 'job-directions'),
    (JobStatus.arrived, 'job-directions'),
    (JobStatus.inProgress, 'job-directions'),
  ]) {
    testWidgets('${status.name}: route and «Открыть на карте» send only the point', (t) async {
      final links = await _pump(t, _job(status, latitude: 43.24, longitude: 76.89));
      await _tapByTime(t, find.byKey(Key(routeKey)));
      for (final key in ['route-start', 'maps-app-dgis']) {
        await _tapByTime(t, find.byKey(Key(key)));
      }
      await _leaveRouteScreen(t);
      await _tap(t, 'map-show');
      await _tap(t, 'maps-app-dgis');
      expect(links.opened.map((u) => Uri.decodeFull('$u')), [
        'dgis://2gis.ru/routeSearch/rsType/car/to/76.890000,43.240000',
        'dgis://2gis.ru/geo/76.890000,43.240000',
      ]);
    });
  }

  testWidgets('assigned: the address row opens the map screen, whose button hands over the route', (t) async {
    final links = await _pump(t, _job(JobStatus.assigned, latitude: 43.24, longitude: 76.89));
    // The map screen keeps animating, so it is pumped by time instead of being left to settle.
    for (final key in ['job-map-open', 'route-start', 'maps-app-dgis']) {
      await t.ensureVisible(find.byKey(Key(key)));
      await t.pump();
      await t.tap(find.byKey(Key(key)));
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
    }
    expect(links.opened.map((u) => Uri.decodeFull('$u')), ['dgis://2gis.ru/routeSearch/rsType/car/to/76.890000,43.240000']);
    await t.pump(const Duration(seconds: 30)); // the route request's own timeout
  });

  testWidgets('completed: the point only, no route', (t) async {
    await _pump(t, _job(JobStatus.completed, latitude: 43.24, longitude: 76.89));
    expect(find.byKey(const Key('map-show')), findsOneWidget);
    expect(find.byKey(const Key('map-route')), findsNothing);
  });

  testWidgets('without coordinates the sheet only copies the address', (t) async {
    final links = await _pump(t, _job(JobStatus.accepted));
    expect(find.byKey(const Key('map-route')), findsNothing);
    Future<void> sheetOnlyCopies() async {
      expect(find.byKey(const Key('maps-copy-address')), findsOneWidget);
      expect(find.byKey(const Key('maps-app-dgis')), findsNothing);
      expect(find.byKey(const Key('maps-web-dgis')), findsNothing);
      Navigator.of(t.element(find.byKey(const Key('maps-sheet')))).pop();
      await t.pumpAndSettle();
    }

    await _tap(t, 'job-directions');
    expect(find.byKey(const Key('job-map-nopoint')), findsOneWidget);
    await t.tap(find.text('Открыть маршрут'));
    await t.pumpAndSettle();
    await sheetOnlyCopies();
    Navigator.of(t.element(find.byType(JobMapScreen))).pop();
    await t.pumpAndSettle();
    await _tap(t, 'map-show');
    await sheetOnlyCopies();
    expect(links.opened, isEmpty);
  });

  testWidgets('the client screen and the job screen use the same external map', (t) async {
    final links = await _pump(t, _job(JobStatus.accepted, latitude: 43.24, longitude: 76.89, customerName: 'Айнур М.'));
    await _tap(t, 'job-customer-card');
    await _tap(t, 'map-route');
    await _tap(t, 'maps-app-dgis');
    Navigator.of(t.element(find.byKey(const Key('client-name')))).pop();
    await t.pumpAndSettle();
    await _tap(t, 'map-show');
    await _tap(t, 'maps-app-dgis');
    expect(links.opened.map((u) => Uri.decodeFull(u.path)), ['/routeSearch/rsType/car/to/76.890000,43.240000', '/geo/76.890000,43.240000']);
  });

  test('the remembered navigator lives in the settings store and can be forgotten', () async {
    final secure = InMemoryStore();
    final launcher = MapsLauncher(store: SecureNavigatorStore(secure));
    await launcher.setPreferred(NavApp.dgis);
    expect(await secure.read(NavigatorChoiceStore.key), 'dgis');
    expect(await launcher.preferred(), NavApp.dgis);
    await launcher.setPreferred(null);
    expect(await secure.read(NavigatorChoiceStore.key), isNull);
  });
}
