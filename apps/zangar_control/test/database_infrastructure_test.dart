import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/flags/platform_flags.dart';
import 'package:zangar_control/registry/shard_registry_api.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_shell.dart';
import 'package:zangar_control/ui/infrastructure/database_infrastructure_screen.dart';
import 'package:zangar_control/ui/localization/infrastructure.dart';
import 'package:zangar_design/zangar_design.dart';

import 'catalog_test.dart' show FakeCatalog;
import 'support/flags_fake.dart';
import 'onboarding_test.dart' show FakePartners;
import 'support/admin_fakes.dart';
import 'support/shot.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi;

// Test fixtures only: the deployed registry is empty.
const _overview = {
  'version': 7,
  'shards': [
    {'code': 'home-1', 'domain': 'home', 'state': 'ACTIVE', 'poolMaxSize': 5},
    {'code': 'beauty-1', 'domain': 'beauty', 'state': 'DRAINING', 'poolMaxSize': 5},
  ],
  'routes': [
    {
      'domain': 'home',
      'cityId': '11111111-2222-3333-8444-555555555555',
      'citySlug': 'almaty',
      'logicalShard': 'home-l1',
      'physicalShard': 'home-1',
      'routingVersion': 2,
      'state': 'ACTIVE',
      'updatedAt': '2026-12-28T10:15:00Z',
    },
  ],
};
const _migrations = [
  {
    'id': 'm1',
    'domain': 'home',
    'citySlug': 'almaty',
    'sourceShard': 'home-l1',
    'targetShard': 'home-l2',
    'status': 'ROLLED_BACK',
    'startedAt': '2026-12-27T08:00:00Z',
    'finishedAt': null,
  },
];
const _changes = [
  {
    'id': 12,
    'table': 'physical_shard',
    'operation': 'UPDATE',
    'entity': 'beauty-1',
    'changedBy': 'registry_owner',
    'changedAt': '2026-12-28T09:00:00Z',
  },
];

/// The real HTTP client over canned answers; [status] maps a path suffix to a failure.
HttpShardRegistryApi _api({
  Object overview = _overview,
  Object migrations = _migrations,
  Object changes = _changes,
  Map<String, (int, String)> status = const {},
  List<http.BaseRequest>? log,
}) => HttpShardRegistryApi(
  baseUrl: 'https://console.example',
  send: (build) async {
    final request = build();
    log?.add(request);
    final path = request.url.path;
    for (final e in status.entries) {
      if (path.endsWith(e.key)) return http.Response('{"code":"${e.value.$2}"}', e.value.$1);
    }
    final body = path.endsWith('/migrations') ? migrations : (path.endsWith('/changes') ? changes : overview);
    return http.Response(jsonEncode(body), 200);
  },
);

const _empty = {'version': 1, 'shards': <Object>[], 'routes': <Object>[]};

Future<void> _pump(WidgetTester t, ShardRegistryApi api, {Size size = const Size(1300, 2000), String lang = 'ru'}) async {
  await setView(t, size, locale: lang);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      locale: Locale(lang),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: DatabaseInfrastructureScreen(api: api)),
    ),
  );
  await t.pumpAndSettle();
}

Widget _console(ControlAccess? access, ShardRegistryApi? registry, AppSettings settings, [PlatformFlags? flags]) => ListenableBuilder(
  listenable: access ?? settings,
  builder: (context, _) => ControlShell(
    api: FakeApi([]),
    partners: FakePartners(),
    support: FakeSupport(),
    catalog: FakeCatalog(),
    access: access,
    registry: registry,
    flags: flags,
    settings: settings,
    onSignOut: () {},
  ),
);

void main() {
  test('only reads, and only the three registry routes', () async {
    final log = <http.BaseRequest>[];
    final api = _api(log: log);
    final overview = await api.overview();
    final migrations = await api.migrations();
    final changes = await api.changes();
    expect([for (final r in log) '${r.method} ${r.url.path}'], [
      'GET /api/v1/control/shard-registry',
      'GET /api/v1/control/shard-registry/migrations',
      'GET /api/v1/control/shard-registry/changes',
    ]);
    expect(overview.version, 7);
    expect(overview.routes.single.citySlug, 'almaty');
    expect(migrations.single.finishedAt, isNull);
    expect(changes.single.entity, 'beauty-1');
  });

  test('without a service address nothing is sent', () async {
    var sent = 0;
    final api = HttpShardRegistryApi(
      baseUrl: '',
      send: (build) async {
        sent++;
        return http.Response('', 200);
      },
    );
    await expectLater(
      api.overview(),
      throwsA(isA<ControlApiException>().having((e) => e.code, 'code', 'registry_not_configured')),
    );
    expect(sent, 0);
  });

  test('RU, KK and EN have the same keys', () {
    expect(infrastructureKk.keys.toSet(), infrastructureRu.keys.toSet());
    expect(infrastructureEn.keys.toSet(), infrastructureRu.keys.toSet());
  });

  testWidgets('shows what the registry answered', (t) async {
    await _pump(t, _api());
    for (final id in ['shards', 'routes', 'migrations', 'changes']) {
      expect(find.byKey(Key('dbi-$id-table')), findsOneWidget, reason: id);
    }
    expect(find.text('Версия реестра: 7'), findsOneWidget);
    expect(find.text('almaty'), findsNWidgets(2));
    expect(find.text('Выводится'), findsOneWidget);
    expect(find.text('Откат'), findsOneWidget);
    expect(find.text('home-l1 → home-l2'), findsOneWidget);
    expect(find.textContaining('Версия: '), findsWidgets);
  });

  testWidgets('narrow screens use cards and do not overflow', (t) async {
    await _pump(t, _api(), size: const Size(390, 2400), lang: 'kk');
    expect(find.byKey(const Key('dbi-routes-cards')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('an empty registry says so in each section', (t) async {
    await _pump(t, _api(overview: _empty, migrations: <Object>[], changes: <Object>[]), lang: 'en');
    for (final id in ['shards', 'routes', 'migrations', 'changes']) {
      expect(find.byKey(Key('dbi-$id-empty')), findsOneWidget, reason: id);
    }
    expect(find.text('No shards are registered.'), findsOneWidget);
  });

  for (final (name, status, code, key) in [
    ('a refusal', 403, 'forbidden', 'dbi-forbidden'),
    ('a pass-through that is off', 503, 'registry_not_configured', 'dbi-not-configured'),
    ('a missing service', 404, 'not_found', 'dbi-unavailable'),
    ('a failing service', 502, 'registry_rejected_token', 'dbi-unavailable'),
  ]) {
    testWidgets('$name shows no data at all', (t) async {
      await _pump(t, _api(status: {'/shard-registry': (status, code)}));
      expect(find.byKey(Key(key)), findsOneWidget);
      expect(find.byKey(const Key('dbi-content')), findsNothing);
      expect(find.text('home-l1 → home-l2'), findsNothing);
    });
  }

  testWidgets('a refusal on refresh removes the data shown before', (t) async {
    final status = <String, (int, String)>{};
    await _pump(t, _api(status: status));
    expect(find.byKey(const Key('dbi-content')), findsOneWidget);
    status['/shard-registry'] = (403, 'forbidden');
    await t.tap(find.byKey(const Key('dbi-refresh')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dbi-forbidden')), findsOneWidget);
    expect(find.text('home-1'), findsNothing);
  });

  testWidgets('a section that fails says so and leaves the others', (t) async {
    await _pump(t, _api(status: {'/migrations': (404, 'not_found')}));
    expect(find.byKey(const Key('dbiMigrations-error')), findsOneWidget);
    expect(find.byKey(const Key('dbi-shards-table')), findsOneWidget);
    expect(find.byKey(const Key('dbi-changes-table')), findsOneWidget);
  });

  testWidgets('the menu entry appears only for an operator with permissions', (t) async {
    Future<void> open(ControlAccess? access, ShardRegistryApi? registry) async {
      await setView(t, const Size(1400, 1200));
      await t.pumpWidget(
        MaterialApp(
          theme: zangarLightTheme(),
          supportedLocales: const [Locale('ru')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: _console(access, registry, AppSettings()),
        ),
      );
      await access?.load();
      await t.pumpAndSettle();
    }

    final entry = find.byKey(const Key('tab-infrastructure'));
    await open(null, _api());
    expect(entry, findsNothing);
    await open(makeAccess(admin: FakeAdmin(perms: const {})), _api());
    expect(entry, findsNothing);
    await open(makeAccess(admin: FakeAdmin()..meError = forbidden), _api());
    expect(entry, findsNothing);
    await open(makeAccess(admin: FakeAdmin(perms: const {'ORDERS_READ'})), null);
    expect(entry, findsNothing);
    await open(makeAccess(admin: FakeAdmin(perms: const {'ORDERS_READ'})), _api());
    await go(t, 'tab-infrastructure');
    expect(find.byKey(const Key('section-infrastructure')), findsOneWidget);
    expect(find.byKey(const Key('dbi-content')), findsOneWidget);
  });

  testWidgets('a wide console shows the flags card beside the registry', (t) async {
    await setView(t, const Size(1400, 1200));
    final access = makeAccess(admin: FakeAdmin(perms: const {...allAdminPerms}));
    final flags = PlatformFlags(FakeFlags().api);
    await flags.load();
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        supportedLocales: const [Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: _console(access, _api(), AppSettings(), flags),
      ),
    );
    await access.load();
    await t.pumpAndSettle();
    await go(t, 'tab-infrastructure');
    expect(find.byKey(const Key('dbi-content')), findsOneWidget);
    expect(find.byKey(const Key('flag-beauty.enabled')), findsOneWidget);
  });

  // Opt-in captures with fixture data (see support/shot.dart).
  for (final (name, mode, lang, registry) in [
    ('ctrl-db-infrastructure-light', ThemeMode.light, 'ru', () => _api()),
    ('ctrl-db-infrastructure-dark', ThemeMode.dark, 'ru', () => _api()),
    ('ctrl-db-infrastructure-empty-light', ThemeMode.light, 'en', () => _api(overview: _empty, migrations: <Object>[], changes: <Object>[])),
    ('ctrl-db-infrastructure-unconnected-dark', ThemeMode.dark, 'kk', () => _api(status: {'/shard-registry': (503, 'registry_not_configured')})),
  ]) {
    testWidgets('capture $name', skip: !shotsEnabled, (t) async {
      final access = makeAccess(admin: FakeAdmin(perms: const {...allAdminPerms}));
      await captureScreen(
        t,
        name,
        _console(access, registry(), AppSettings()),
        logical: const Size(1672, 1100),
        mode: mode,
        locale: Locale(lang),
        settle: (t) async {
          await access.load();
          await t.pumpAndSettle();
          await t.tap(find.byKey(const Key('tab-infrastructure')));
          await t.pumpAndSettle();
        },
      );
    });
  }
}
