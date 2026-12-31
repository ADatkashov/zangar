import 'package:zangar_control/restrictions/restrictions_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/admin/admin_api.dart';
import 'package:zangar_control/clients/client_directory_api.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_shell.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog_test.dart' show FakeCatalog;
import '../onboarding_test.dart' show FakePartners;
import '../support_test.dart' show FakeSupport;
import '../ui_test.dart' show FakeApi;

/// A super admin: the administration rights plus the section rights that role always carries (ADR-016).
const allAdminPerms = {
  'ORDERS_READ',
  'CATALOG_WRITE',
  'PARTNERS_MANAGE',
  'DISPUTES_RESOLVE',
  'ADMINS_MANAGE',
  'AUDIT_READ',
  'CLIENTS_READ',
  'CLIENTS_ADDRESSES_READ',
  'CLIENTS_BLOCK',
};

Operator op(String subject, String name, String role, {bool active = true}) => (
  subject: subject,
  displayName: name,
  role: role,
  active: active,
  invitedBy: 'boot',
  createdAt: DateTime.utc(2026, 12, 20, 9, 30),
  updatedAt: DateTime.utc(2026, 12, 20, 9, 30),
  deactivatedAt: null,
);

class FakeAdmin implements AdminApi {
  FakeAdmin({this.perms = allAdminPerms, this.self = 'me-1', List<Operator>? items})
    : items = items ?? [op('me-1', 'Ayan Admin', 'super_admin'), op('s-2', 'Aigerim Support', 'support'), op('s-3', 'Dana Off', 'analyst', active: false)];
  Set<String> perms;
  String self;
  List<Operator> items;
  Object? meError;
  Object? listError;
  Object? writeError;
  final calls = <String>[];
  final listQueries = <Map<String, Object?>>[];
  final auditQueries = <Map<String, Object?>>[];
  List<AuditEntry> audit = [
    for (var i = 1; i <= 25; i++)
      (
        id: i,
        actorSubject: 'me-1',
        actorRole: 'super_admin',
        action: i.isEven ? 'client.viewed' : 'operator.role_changed',
        targetType: i.isEven ? 'client' : 'operator',
        targetId: 'target-$i',
        before: null,
        after: null,
        reason: i == 1 ? 'проверка' : null,
        createdAt: DateTime.utc(2026, 12, 22, 10, i),
      ),
  ];

  @override
  Future<OperatorMe> me() async {
    if (meError != null) throw meError!;
    return (subject: self, role: perms.isEmpty ? null : 'super_admin', bootstrap: false, permissions: perms);
  }

  @override
  Future<OperatorPage> list({String? role, bool? active, String q = '', int limit = 20, int offset = 0}) async {
    listQueries.add({'role': role, 'active': active, 'q': q, 'offset': offset});
    if (listError != null) throw listError!;
    final f = [
      for (final o in items)
        if ((role == null || o.role == role) && (active == null || o.active == active) && (q.isEmpty || o.displayName.toLowerCase().contains(q.toLowerCase()))) o,
    ];
    return (total: f.length, items: f.skip(offset).take(limit).toList(), bootstrapSubjects: const ['s-boot']);
  }

  Future<Operator> _write(String call, String subject, Operator Function(Operator) change) async {
    calls.add(call);
    if (writeError != null) throw writeError!;
    final i = items.indexWhere((o) => o.subject == subject);
    final updated = change(items[i]);
    items = [...items]..[i] = updated;
    return updated;
  }

  final exports = <(String?, bool?, String)>[];

  @override
  Future<String> exportCsv({String? role, bool? active, String q = ''}) async {
    exports.add((role, active, q));
    return 'subject,display_name';
  }

  @override
  Future<Operator> invite({required String subject, required String displayName, required String role}) async {
    calls.add('invite:$subject:$displayName:$role');
    if (writeError != null) throw writeError!;
    final created = op(subject, displayName, role);
    items = [...items, created];
    return created;
  }

  @override
  Future<Operator> changeRole(String subject, String role, {String? reason}) =>
      _write('role:$subject:$role:${reason ?? ''}', subject, (o) => op(o.subject, o.displayName, role, active: o.active));

  @override
  Future<Operator> deactivate(String subject, {String? reason}) =>
      _write('deactivate:$subject:${reason ?? ''}', subject, (o) => op(o.subject, o.displayName, o.role, active: false));

  @override
  Future<Operator> activate(String subject, {String? reason}) =>
      _write('activate:$subject:${reason ?? ''}', subject, (o) => op(o.subject, o.displayName, o.role));

  List<ConfigurationEntry> changes = [];

  @override
  Future<ConfigurationPage> configurationLog({String? actor, String? resourceId, int limit = 50, int offset = 0}) async {
    final f = [
      for (final e in changes)
        if ((actor == null || actor.isEmpty || e.actorSubject == actor) &&
            (resourceId == null || resourceId.isEmpty || e.resourceId == resourceId))
          e,
    ];
    return (total: f.length, items: f.skip(offset).take(limit).toList());
  }

  @override
  Future<AuditPage> auditLog({String? actor, String? action, String? targetType, String? targetId, DateTime? from, DateTime? to, int limit = 50, int offset = 0}) async {
    auditQueries.add({'actor': actor, 'action': action, 'targetId': targetId, 'offset': offset, 'from': from, 'to': to});
    final f = [
      for (final e in audit.reversed)
        if ((action == null || e.action == action) && (targetId == null || targetId.isEmpty || e.targetId == targetId)) e,
    ];
    return (total: f.length, items: f.skip(offset).take(limit).toList());
  }
}

class FakeDirectory implements ClientDirectoryApi {
  ClientBlock? current;
  Object? overviewError;
  Object? addressesError;
  Object? writeError;
  final calls = <String>[];
  Set<String> blockedSubjects = {};

  @override
  Future<ClientOverview> overview(String subject) async {
    calls.add('overview:$subject');
    if (overviewError != null) throw overviewError!;
    return _overview();
  }

  ClientOverview _overview() => (
    subject: 'u1',
    displayName: 'Айдана',
    orders: 3,
    ordersByStatus: const {'completed': 2, 'pending': 1},
    firstOrderAt: DateTime.utc(2026, 11, 1, 10),
    lastOrderAt: DateTime.utc(2026, 12, 7, 12),
    reviews: 2,
    publishedReviews: 1,
    averageRating: 4.5,
    disputes: 1,
    openDisputes: 1,
    block: current,
  );

  @override
  Future<DirectoryPage<ClientOrder>> orders(String subject, {int limit = 20, int offset = 0}) async => (
    total: 1,
    items: [
      (
        id: 'o1',
        orderNumber: 'Z-100',
        status: 'completed',
        serviceTitle: 'Электрик',
        partnerName: 'Мастер ТОО',
        slotStart: DateTime.utc(2026, 12, 5, 9),
        createdAt: DateTime.utc(2026, 12, 4, 9),
        priceType: 'from',
        priceFrom: 12000,
        currency: 'KZT',
      ),
    ],
  );

  @override
  Future<DirectoryPage<ClientAddress>> addresses(String subject, {int limit = 20, int offset = 0}) async {
    if (addressesError != null) throw addressesError!;
    return (
      total: 1,
      items: [(street: 'Абая 10', apartment: '5', entrance: '2', floor: '3', orders: 2, lastUsedAt: DateTime.utc(2026, 12, 5))],
    );
  }

  @override
  Future<DirectoryPage<ClientReview>> reviews(String subject, {int limit = 20, int offset = 0}) async => (
    total: 1,
    items: [(id: 'r1', orderNumber: 'Z-100', rating: 4, comment: 'Хорошо', published: true, createdAt: DateTime.utc(2026, 12, 6))],
  );

  @override
  Future<DirectoryPage<ClientDispute>> disputes(String subject, {int limit = 20, int offset = 0}) async => (
    total: 1,
    items: [(id: 'd1', orderNumber: 'Z-100', reason: 'Не пришёл', status: 'open', createdAt: DateTime.utc(2026, 12, 6), resolvedAt: null)],
  );

  @override
  Future<ClientBlock> block(String subject, RestrictionTerms terms) async {
    final reason = terms.reason;
    calls.add('block:$subject:$reason');
    if (writeError != null) throw writeError!;
    blockedSubjects.add(subject);
    return current = (reason: reason, blockedAt: DateTime.utc(2026, 12, 23, 8), blockedBy: 'me-1');
  }

  @override
  Future<void> unblock(String subject, {required String reason}) async {
    calls.add('unblock:$subject:$reason');
    if (writeError != null) throw writeError!;
    blockedSubjects.remove(subject);
    current = null;
  }

  @override
  Future<DirectoryPage<BlockedClient>> blocked({int limit = 20, int offset = 0}) async => (
    total: blockedSubjects.length,
    items: [
      for (final s in blockedSubjects) (subject: s, displayName: null, reason: 'x', blockedAt: DateTime.utc(2026, 12, 20), blockedBy: 'me-1'),
    ],
  );
}

ControlAccess makeAccess({FakeAdmin? admin, FakeDirectory? directory}) =>
    ControlAccess(admin: admin ?? FakeAdmin(), directory: directory ?? FakeDirectory());

Future<void> setView(WidgetTester t, Size size, {String locale = 'ru', Brightness brightness = Brightness.light}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
  t.platformDispatcher.localesTestValue = [Locale(locale)];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
}

/// The real shell with an operator access object; rebuilds when access loads (as ControlApp does).
Future<void> pumpShell(WidgetTester t, ControlAccess? access, {Size size = const Size(1400, 900), String locale = 'ru', Brightness brightness = Brightness.light, bool load = true}) async {
  await setView(t, size, locale: locale, brightness: brightness);
  final settings = AppSettings();
  final Widget app = MaterialApp(
      theme: zangarLightTheme(),
      darkTheme: zangarDarkTheme(),
      themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: ListenableBuilder(
        listenable: access ?? settings,
        builder: (context, _) => ControlShell(
          api: FakeApi([]),
          partners: FakePartners(),
          support: FakeSupport(),
          catalog: FakeCatalog(),
          access: access,
          settings: settings,
          onSignOut: () {},
        ),
      ),
    );
  // As ControlApp does: screens below the shell read the permissions from the scope.
  await t.pumpWidget(access == null ? app : AccessScope(access: access, child: app));
  if (load) await access?.load();
  await t.pumpAndSettle();
}

Future<void> go(WidgetTester t, String key) async {
  if (find.byKey(Key(key)).evaluate().isEmpty) {
    await t.tap(find.byKey(const Key('tab-more')));
    await t.pumpAndSettle();
  }
  if (find.byKey(Key(key)).evaluate().isEmpty) {
    await t.scrollUntilVisible(
      find.byKey(Key(key)),
      120,
      scrollable: find.descendant(of: find.byKey(const Key('control-sidebar')), matching: find.byType(Scrollable)).first,
    );
    await t.pumpAndSettle();
  }
  // A sidebar row can be built yet lie below the fold.
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

const forbidden = ControlApiException(403, 'forbidden');
