import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/analytics/analytics_sample.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/settings/platform_settings_api.dart';
import 'package:zangar_control/ui/settings/integrations_screen.dart';
import 'package:zangar_control/ui/settings/maintenance_screen.dart';
import 'package:zangar_control/ui/settings/notification_settings_screen.dart';
import 'package:zangar_control/ui/settings/order_policy_screen.dart';
import 'package:zangar_control/ui/settings/platform_settings_card.dart';
import 'package:zangar_design/zangar_design.dart';

import 'support/admin_fakes.dart' show FakeAdmin;
import 'support/shot.dart';

class _Api implements PlatformSettingsApi {
  final calls = <String>[];
  bool fail = false;
  Map<String, dynamic> state = {'enabled': false, 'inForce': false, 'message': null, 'window': null, 'updatedAt': '2026-12-20T10:00:00Z', 'journal': <dynamic>[]};

  @override
  Future<Map<String, dynamic>> notifications({String? app, String? category, String? q, int offset = 0, int limit = 20}) async {
    calls.add('notifications:$app:$category:$offset');
    if (fail) throw Exception('offline');
    return {
      'channels': [
        {'key': 'push', 'status': 'connected', 'note': 'Firebase Cloud Messaging sender is active'},
        {'key': 'sms', 'status': 'not_configured', 'note': 'Transactional SMS is not sent by this service'},
      ],
      'delivery': {'devices': 4, 'queued': 0, 'accepted': 12, 'dead': 1, 'suppressed': 0, 'lastAcceptedAt': '2026-12-22T09:30:00Z'},
      'templateTotal': 25,
      'templates': [
        {'code': 'home:client:confirm', 'app': 'client', 'event': 'confirm', 'category': 'orders', 'highPriority': true, 'silent': false, 'locales': ['en', 'kk', 'ru'], 'channels': ['push']},
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> integrations() async => {
    'counts': {'connected': 1, 'sandbox': 1, 'not_configured': 0, 'external': 0, 'not_available': 0},
    'items': [
      {'key': 'payments', 'status': 'sandbox', 'provider': 'mock', 'todayCount': 2, 'lastActivityAt': '2026-12-22T09:30:00Z', 'note': 'Provider webhook is disabled'},
      {'key': 'push', 'status': 'connected', 'provider': 'fcm', 'todayCount': null, 'lastActivityAt': null, 'note': null},
    ],
  };

  Map<String, dynamic> policy = {'decisionWindowMinutes': 60, 'minLeadMinutes': 120, 'version': 3, 'updatedAt': '2026-12-20T10:00:00Z', 'journal': <dynamic>[]};

  @override
  Future<Map<String, dynamic>> orderPolicy() async => policy;

  @override
  Future<Map<String, dynamic>> setOrderPolicy({required int decisionWindowMinutes, required int minLeadMinutes, required int version}) async {
    calls.add('policy:$decisionWindowMinutes:$minLeadMinutes:$version');
    return policy = {...policy, 'decisionWindowMinutes': decisionWindowMinutes, 'minLeadMinutes': minLeadMinutes, 'version': version + 1};
  }

  @override
  Future<Map<String, dynamic>> maintenance() async => state;

  @override
  Future<Map<String, dynamic>> setMaintenanceMode({required bool enabled, String? message}) async {
    calls.add('mode:$enabled:$message');
    return state = {...state, 'enabled': enabled, 'inForce': enabled, 'message': message};
  }

  @override
  Future<Map<String, dynamic>> scheduleWindow({required DateTime startsAt, required DateTime endsAt, required String reason}) async => state;

  @override
  Future<Map<String, dynamic>> clearWindow() async => state;

  @override
  Future<Map<String, dynamic>> integrityCheck() async => {
    'checkedAt': '2026-12-22T09:30:00Z',
    'status': 'warning',
    'checks': [
      {'key': 'push_dead_letters', 'status': 'warning', 'count': 1},
    ],
  };
}

Widget _app(Widget home, {ControlAccess? access}) => MaterialApp(
  theme: zangarLightTheme(),
  locale: const Locale('en'),
  supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  builder: (context, child) => access == null ? child! : AccessScope(access: access, child: child!),
  home: Builder(
    builder: (context) => Scaffold(
      body: TextButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => home)), child: const Text('open')),
    ),
  ),
);

Future<void> _open(WidgetTester t, Widget home, {ControlAccess? access}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(900, 2400);
  addTearDown(t.view.reset);
  await t.pumpWidget(_app(home, access: access));
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('profile card: every entry opens its settings screen', (t) async {
    final screens = {'notifications': NotificationSettingsScreen, 'orderPolicy': OrderPolicyScreen, 'integrations': IntegrationsScreen, 'maintenance': MaintenanceScreen};
    for (final MapEntry(key: entry, value: screen) in screens.entries) {
      await _open(t, Scaffold(body: PlatformSettingsCard(api: _Api())));
      await t.tap(find.byKey(Key('set-open-$entry')));
      await t.pumpAndSettle();
      expect(find.byType(screen), findsOneWidget, reason: entry);
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('order rules: values out of range are refused, a change carries the version read', (t) async {
    final api = _Api();
    final admin = ControlAccess(admin: FakeAdmin(perms: {Perm.ordersRead, Perm.adminsManage}));
    await admin.load();
    await _open(t, OrderPolicyScreen(api: api), access: admin);
    FilledButton save() => t.widget<FilledButton>(find.byKey(const Key('op-save')));
    expect(save().onPressed, isNull);
    await t.enterText(find.byKey(const Key('op-window')), '5');
    await t.pump();
    expect(save().onPressed, isNull);
    expect(find.text('Allowed 15–240'), findsOneWidget);
    await t.enterText(find.byKey(const Key('op-window')), '90');
    await t.pump();
    await t.tap(find.byKey(const Key('op-save')));
    await t.pumpAndSettle();
    expect(api.calls, ['policy:90:120:3']);
    expect(save().onPressed, isNull);
  });

  testWidgets('order rules: read only without ADMINS_MANAGE', (t) async {
    final reader = ControlAccess(admin: FakeAdmin(perms: {Perm.ordersRead}));
    await reader.load();
    await _open(t, OrderPolicyScreen(api: _Api()), access: reader);
    expect(find.byKey(const Key('op-save')), findsNothing);
    expect(t.widget<TextField>(find.byKey(const Key('op-window'))).enabled, isFalse);
  });

  testWidgets('notifications: server data, filters and pager go to the API; no toggles', (t) async {
    final api = _Api();
    await _open(t, NotificationSettingsScreen(api: api));
    expect(find.byKey(const Key('nt-template-home:client:confirm')), findsOneWidget);
    expect(find.byType(Switch), findsNothing);
    await t.tap(find.byKey(const Key('nt-app-pro')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('rv-next')));
    await t.pumpAndSettle();
    expect(api.calls, containsAllInOrder(['notifications:pro:null:0', 'notifications:pro:null:20']));
  });

  testWidgets('notifications: failure shows a retry', (t) async {
    final api = _Api()..fail = true;
    await _open(t, NotificationSettingsScreen(api: api));
    expect(find.byKey(const Key('settings-error')), findsOneWidget);
  });

  testWidgets('integrations show factual statuses and no configure action', (t) async {
    await _open(t, IntegrationsScreen(api: _Api()));
    expect(find.text('Sandbox'), findsWidgets);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('maintenance: Back asks before losing a draft; turning on needs a confirmation', (t) async {
    final api = _Api();
    await _open(t, MaintenanceScreen(api: api));
    await t.tap(find.byKey(const Key('mt-switch')));
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
    await t.tap(find.byKey(const Key('unsaved-stay')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('mt-save-mode')));
    await t.pumpAndSettle();
    expect(api.calls, isEmpty);
    await t.tap(find.byKey(const Key('mt-confirm')));
    await t.pumpAndSettle();
    expect(api.calls, ['mode:true:']);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('unsaved-dialog')), findsNothing);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('maintenance without ADMINS_MANAGE is read only; the integrity check still runs', (t) async {
    final access = ControlAccess(admin: FakeAdmin());
    await _open(t, MaintenanceScreen(api: _Api()), access: access);
    expect(find.byKey(const Key('mt-no-manage')), findsOneWidget);
    expect(find.byKey(const Key('mt-save-mode')), findsNothing);
    expect(find.byKey(const Key('mt-save-window')), findsNothing);
    await t.tap(find.byKey(const Key('mt-integrity-run')));
    await t.pumpAndSettle();
    expect(find.text('Undelivered push messages'), findsOneWidget);
  });

  test('analytics money falls back to the payment list when the ledger misses captured payments', () {
    ControlPayment paid(String status) => ControlPayment(
      intentId: 'i', orderId: 'o', orderNumber: 'Z-1', serviceTitle: 's', partnerName: 'p', status: status,
      provider: 'mock', amountTenge: 2500, commissionTenge: 0, refundedTenge: 0, currency: 'KZT', createdAt: null,
    );
    final gap = AnalyticsSample(payments: [paid('succeeded'), paid('succeeded'), paid('failed')], totals: const {'gmvTenge': 0, 'retainedTenge': 0});
    expect(gap.ledgerIncomplete, isTrue);
    expect(gap.gmvTenge, 5000);
    expect(gap.retainedTenge, 5000);
    final ok = AnalyticsSample(payments: [paid('succeeded')], totals: const {'gmvTenge': 9000, 'retainedTenge': 8000});
    expect(ok.ledgerIncomplete, isFalse);
    expect(ok.gmvTenge, 9000);
    expect(AnalyticsSample(payments: [paid('succeeded')]).gmvTenge, isNull);
  });

  testWidgets('design capture', skip: !shotsEnabled, (t) async {
    const size = Size(412, 915);
    for (final (name, screen) in <(String, Widget)>[
      ('ps-112-notifications', NotificationSettingsScreen(api: _Api())),
      ('ps-115-integrations', IntegrationsScreen(api: _Api())),
      ('ps-117-maintenance', MaintenanceScreen(api: _Api())),
    ]) {
      await captureScreen(t, name, screen, logical: size, locale: const Locale('ru'));
    }
  });
}
