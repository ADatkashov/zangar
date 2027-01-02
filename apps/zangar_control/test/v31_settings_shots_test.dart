import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/admin/admin_api.dart';
import 'package:zangar_control/auth/control_auth.dart';
import 'package:zangar_control/auth/web_auth_browser.dart';
import 'package:zangar_control/flags/flags_screen.dart';
import 'package:zangar_control/flags/platform_flags.dart';
import 'package:zangar_control/registry/shard_registry_api.dart';
import 'package:zangar_control/settings/platform_settings_api.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_shell.dart';
import 'package:zangar_control/ui/access_denied_screen.dart';
import 'package:zangar_control/ui/blocked_screen.dart';
import 'package:zangar_control/ui/infrastructure/database_infrastructure_screen.dart';
import 'package:zangar_control/ui/settings/integrations_screen.dart';
import 'package:zangar_control/ui/settings/maintenance_screen.dart';
import 'package:zangar_control/ui/settings/notification_settings_screen.dart';
import 'package:zangar_control/ui/settings/order_policy_screen.dart';
import 'package:zangar_control/ui/sign_in_screen.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'catalog_test.dart' show FakeAccountSecurity, FakeCatalog;
import 'onboarding_test.dart' show FakePartners;
import 'support/admin_fakes.dart';
import 'support/flags_fake.dart';
import 'support/notice_fakes.dart';
import 'support/shot.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi;

/// V3.1 captures of settings, administrators, security, flags, infrastructure, notifications and sign-in
/// (Figma 127:247286 … 127:247663, 127:245569, 127:245586), with synthetic data.
const _desk = Size(1440, 900);
const _phone = Size(390, 844);
const _inner = Size(1184, 836);

List<Operator> _operators() {
  Operator o(String s, String n, String r, int m, int d, {bool active = true}) => (
    subject: s,
    displayName: n,
    role: r,
    active: active,
    invitedBy: '17bc0000-0000-4000-8000-0000000000d9',
    createdAt: DateTime.utc(2026, m, d, 9),
    updatedAt: DateTime.utc(2026, 12, 3, 9),
    deactivatedAt: null,
  );
  return [
    o('51a00000-0000-4000-8000-0000000000c2', 'Асель О.', 'support', 3, 12),
    o('9fe30000-0000-4000-8000-000000000007', 'Тимур Б.', 'finance', 4, 2),
    o('17bc0000-0000-4000-8000-0000000000d9', 'Арман К.', 'super_admin', 1, 10),
    o('44d10000-0000-4000-8000-00000000008a', 'Динара С.', 'catalog', 6, 18),
    o('c8020000-0000-4000-8000-000000000051', 'Мади Е.', 'marketing_manager', 9, 3),
    o('6a9d0000-0000-4000-8000-0000000000f4', 'Алмас Т.', 'analyst', 10, 7, active: false),
  ];
}

FakeAdmin _admin() => FakeAdmin(self: '17bc0000-0000-4000-8000-0000000000d9', items: _operators())
  ..audit = [
    for (final (i, action, type, id, reason) in [
      (1, 'client.viewed', 'client', 'a1f40000-0000-4000-8000-0000000092c0', null),
      (2, 'client.blocked', 'client', 'd9a30000-0000-4000-8000-000000006e15', 'Повторные отмены у двери.'),
      (3, 'operator.exported', 'operators', 'list', null),
      (4, 'operator.role_changed', 'operator', '44d10000-0000-4000-8000-00000000008a', null),
      (5, 'client.addresses_viewed', 'client', '7be20000-0000-4000-8000-00000000104a', null),
    ])
      (
        id: i,
        actorSubject: '51a00000-0000-4000-8000-0000000000c2',
        actorRole: 'support',
        action: action,
        targetType: type,
        targetId: id,
        before: action == 'client.blocked' ? <String, dynamic>{'blocked': false} : null,
        after: action == 'client.blocked' ? <String, dynamic>{'blocked': true} : null,
        reason: reason,
        createdAt: DateTime.utc(2026, 12, 20 + i, 9, 12),
      ),
  ];

class _Registry implements ShardRegistryApi {
  @override
  Future<RegistryOverview> overview() async => RegistryOverview(
    version: 7,
    shards: const [
      RegistryShard(code: 'home-kz-1', domain: 'home-services', state: 'ACTIVE', poolMaxSize: 20),
      RegistryShard(code: 'identity-1', domain: 'identity', state: 'ACTIVE', poolMaxSize: 10),
      RegistryShard(code: 'beauty-1', domain: 'beauty', state: 'DISABLED', poolMaxSize: 10),
    ],
    routes: [
      for (final c in ['almaty', 'astana', 'shymkent'])
        RegistryRoute(
          domain: 'home',
          cityId: '11111111-2222-3333-8444-555555555555',
          citySlug: c,
          logicalShard: 'home',
          physicalShard: 'home-kz-1',
          routingVersion: 2,
          state: 'ACTIVE',
          updatedAt: DateTime(2026, 12, 28, 10, 15),
        ),
    ],
  );
  @override
  Future<List<RegistryMigration>> migrations() async => const [];
  @override
  Future<List<RegistryChange>> changes() async => [
    RegistryChange(id: 12, table: 'physical_shard', operation: 'UPDATE', entity: 'beauty-1', changedBy: 'registry_owner', changedAt: DateTime(2026, 12, 28, 9)),
  ];
}

class _Platform implements PlatformSettingsApi {
  @override
  Future<Map<String, dynamic>> notifications({String? app, String? category, String? q, int offset = 0, int limit = 20}) async => {
    'channels': [
      {'key': 'push', 'status': 'connected', 'note': 'Firebase Cloud Messaging sender is active'},
      {'key': 'sms', 'status': 'not_configured', 'note': 'Transactional SMS is not sent by this service'},
    ],
    'delivery': {'devices': 4, 'queued': 0, 'accepted': 12, 'dead': 1, 'suppressed': 0, 'lastAcceptedAt': '2026-12-22T09:30:00Z'},
    'templateTotal': 3,
    'templates': [
      for (final (app, code) in [('client', 'confirm'), ('business', 'new'), ('control', 'dispute')])
        {'code': 'home:$app:$code', 'app': app, 'event': code, 'category': 'orders', 'highPriority': app == 'client', 'silent': false, 'locales': ['en', 'kk', 'ru'], 'channels': ['push']},
    ],
  };
  @override
  Future<Map<String, dynamic>> integrations() async => {
    'counts': {'connected': 1, 'sandbox': 2, 'not_configured': 1, 'external': 1, 'not_available': 1},
    'items': [
      {'key': 'sms', 'status': 'sandbox'},
      {'key': 'payments', 'status': 'sandbox', 'provider': 'mock', 'todayCount': 2, 'lastActivityAt': '2026-12-22T09:30:00Z'},
      {'key': 'push', 'status': 'not_configured'},
      {'key': 'maps', 'status': 'external'},
      {'key': 'email', 'status': 'not_available'},
    ],
  };
  @override
  Future<Map<String, dynamic>> orderPolicy() async =>
      {'decisionWindowMinutes': 60, 'minLeadMinutes': 120, 'version': 3, 'updatedAt': '2026-12-20T10:00:00Z', 'journal': <dynamic>[]};
  @override
  Future<Map<String, dynamic>> setOrderPolicy({required int decisionWindowMinutes, required int minLeadMinutes, required int version}) => orderPolicy();
  @override
  Future<Map<String, dynamic>> maintenance() async => {
    'enabled': false,
    'inForce': false,
    'message': null,
    'window': null,
    'updatedAt': '2026-12-20T10:00:00Z',
    'journal': [
      {'at': '2026-12-20T10:00:00Z', 'action': 'mode_off'},
    ],
  };
  @override
  Future<Map<String, dynamic>> setMaintenanceMode({required bool enabled, String? message}) => maintenance();
  @override
  Future<Map<String, dynamic>> scheduleWindow({required DateTime startsAt, required DateTime endsAt, required String reason}) => maintenance();
  @override
  Future<Map<String, dynamic>> clearWindow() => maintenance();
  @override
  Future<Map<String, dynamic>> integrityCheck() async => {'checkedAt': '2026-12-22T09:30:00Z', 'status': 'ok', 'checks': <dynamic>[]};
}

Widget _shell() {
  final access = makeAccess(admin: _admin());
  final settings = AppSettings();
  access.load();
  return AccessScope(
    access: access,
    child: ListenableBuilder(
      listenable: access,
      builder: (context, _) => ControlShell(
        api: FakeApi([]),
        partners: FakePartners(),
        support: FakeSupport(),
        catalog: FakeCatalog(),
        orders: FakeNoticeOrders(),
        access: access,
        accountSecurity: FakeAccountSecurity(),
        settings: settings,
        onSignOut: () {},
      ),
    ),
  );
}

Widget _scoped(Widget child) {
  final access = makeAccess(admin: _admin());
  access.load();
  return AccessScope(access: access, child: ListenableBuilder(listenable: access, builder: (_, _) => Scaffold(body: child)));
}

Future<void> _tap(WidgetTester t, String key) async {
  if (find.byKey(Key(key)).evaluate().isEmpty && key.startsWith('tab-')) {
    if (find.byKey(const Key('tab-more')).evaluate().isNotEmpty) {
      await t.tap(find.byKey(const Key('tab-more')));
      await t.pumpAndSettle();
    }
    if (find.byKey(Key(key)).evaluate().isEmpty) {
      await t.scrollUntilVisible(find.byKey(Key(key)), 120,
          scrollable: find.descendant(of: find.byKey(const Key('control-sidebar')), matching: find.byType(Scrollable)).first);
    }
  }
  final f = find.byKey(Key(key));
  if (f.evaluate().isEmpty) return;
  await t.ensureVisible(f.first);
  await t.pumpAndSettle();
  await t.tap(f.first);
  await t.pumpAndSettle();
}

const _modes = [('', _desk, ThemeMode.light), ('-phone', _phone, ThemeMode.light), ('-dark', _desk, ThemeMode.dark)];

void main() {
  const screens = <String, List<String>>{
    'admins': ['tab-admins'],
    'admin-invite': ['tab-admins', 'admin-invite'],
    'audit': ['tab-admins', 'admin-tab-audit', 'audit-4'],
    'settings': ['tab-settings'],
    'security': ['tab-security'],
    'notifications': ['tab-notifications'],
  };
  for (final e in screens.entries) {
    for (final (suffix, size, mode) in _modes) {
      testWidgets('capture v31 ${e.key}$suffix', skip: !shotsEnabled, (t) async {
        await captureScreen(t, '${e.key}$suffix', _shell(), logical: size, mode: mode, settle: (t) async {
          await t.pumpAndSettle();
          for (final key in e.value) {
            await _tap(t, key);
          }
        });
      });
    }
  }

  final direct = <String, Widget Function()>{
    'integrations': () => _scoped(IntegrationsScreen(api: _Platform())),
    'maintenance': () => _scoped(MaintenanceScreen(api: _Platform())),
    'templates': () => _scoped(NotificationSettingsScreen(api: _Platform())),
    'order-policy': () => _scoped(OrderPolicyScreen(api: _Platform())),
    'infrastructure': () => _scoped(DatabaseInfrastructureScreen(api: _Registry())),
    'no-access': () => _scoped(AccessDeniedScreen(onHome: () {}, onSettings: () {})),
    'blocked': () => _scoped(const BlockedScreen(icon: Icons.account_balance_wallet_outlined, title: 'Финансы', body: 'Раздел пока недоступен.')),
  };
  for (final e in direct.entries) {
    for (final (suffix, size, mode) in _modes) {
      testWidgets('capture v31 ${e.key}$suffix', skip: !shotsEnabled, (t) async {
        await captureScreen(t, '${e.key}$suffix', e.value(), logical: suffix == '-phone' ? size : _inner, mode: mode);
      });
    }
  }

  for (final (suffix, size, mode) in _modes) {
    testWidgets('capture v31 flags$suffix', skip: !shotsEnabled, (t) async {
      final flags = PlatformFlags(FakeFlags().api);
      await flags.load();
      await captureScreen(t, 'flags$suffix', Scaffold(body: FlagsScreen(flags: flags, canChange: true)),
          logical: suffix == '-phone' ? size : _inner, mode: mode);
    });

    testWidgets('capture v31 flags-registry$suffix', skip: !shotsEnabled || suffix == '-phone', (t) async {
      final flags = PlatformFlags(FakeFlags().api);
      await flags.load();
      await captureScreen(
          t,
          'flags-registry$suffix',
          _scoped(DatabaseInfrastructureScreen(api: _Registry(), side: FlagsScreen(flags: flags, canChange: true, cardOnly: true))),
          logical: _inner,
          mode: mode);
    });

    testWidgets('capture v31 sign-in$suffix', skip: !shotsEnabled, (t) async {
      final auth = ControlAuth(
        session: IdentitySession(
          config: IdentityConfig.forApp(IdentityApp.control, issuer: 'https://issuer.test'),
          browser: WebAuthBrowser(),
          store: InMemoryStore(),
        ),
      );
      addTearDown(auth.dispose);
      await auth.bootstrap();
      await captureScreen(t, 'sign-in$suffix', SignInScreen(auth: auth, onLanguage: (_) {}), logical: size, mode: mode);
      // The DEV in-app phone form.
      await captureScreen(
        t,
        'sign-in-native$suffix',
        SignInScreen(auth: auth, onLanguage: (_) {}, nativePhoneOverride: true),
        logical: size,
        mode: mode,
      );
    });
  }
}
