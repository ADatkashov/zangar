import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/partners/partners_api.dart';
import 'package:zangar_control/ui/company_card_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'companies_test.dart' show FakeCompanies;
import 'support/admin_fakes.dart' show FakeAdmin;
import 'support/shot.dart';

class AuditCompanies extends FakeCompanies implements MemberAuditApi {
  List<MemberChange> changes = [
    MemberChange(
      id: 3,
      actor: 'f3b1c2d4-owner',
      action: 'MEMBER_REMOVED',
      target: '9a8b7c6d-member',
      role: 'STAFF',
      occurredAt: DateTime(2026, 12, 29, 14, 5),
    ),
    MemberChange(
      id: 2,
      actor: 'f3b1c2d4-owner',
      action: 'ROLE_CHANGED',
      target: '9a8b7c6d-member',
      role: 'MANAGER',
      occurredAt: DateTime(2026, 12, 27, 9, 30),
    ),
    MemberChange(
      id: 1,
      actor: 'f3b1c2d4-owner',
      action: 'INVITE_CREATED',
      target: '5e4d3c2b-invite',
      role: 'STAFF',
      occurredAt: DateTime(2026, 12, 20, 18, 0),
    ),
  ];
  Object? failure;
  Completer<void>? gate;
  int auditCalls = 0;

  @override
  Future<List<MemberChange>> memberAudit(String partnerId, {required int limit}) async {
    auditCalls++;
    await gate?.future;
    if (failure != null) throw failure!;
    return changes;
  }
}

const _partner = Partner(id: 'p1', name: 'Мастер ТОО', city: 'Алматы', servicesCount: 4, specialistsCount: 2);

Future<ControlAccess> _access(Set<String> permissions) async {
  final access = ControlAccess(admin: FakeAdmin(perms: permissions));
  await access.load();
  return access;
}

Widget _card(ControlAccess access, PartnersApi api) => AccessScope(
  access: access,
  child: CompanyCardScreen(partner: _partner, partners: api, actions: const {}),
);

Future<void> _pump(WidgetTester t, AuditCompanies api, {Set<String> perms = const {'AUDIT_READ'}, String lang = 'ru'}) async {
  await t.binding.setSurfaceSize(const Size(420, 1400));
  addTearDown(() => t.binding.setSurfaceSize(null));
  final access = await _access(perms);
  await t.pumpWidget(
    AccessScope(
      access: access,
      child: MaterialApp(
        theme: zangarLightTheme(),
        locale: Locale(lang),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: CompanyCardScreen(partner: _partner, partners: api, actions: const {}),
      ),
    ),
  );
}

void main() {
  test('reads the contract path and fields', () async {
    final api = HttpPartnersApi(
      baseUrl: 'https://hs.test',
      send: (build) async {
        final uri = build().url;
        expect(uri.path, '/api/v1/control/partners/p1/member-audit');
        expect(uri.queryParameters, {'limit': '100'});
        return http.Response(
          '[{"id":7,"actor":"a","action":"ROLE_CHANGED","target":"b","role":"VIEWER","occurredAt":"2026-12-29T09:00:00Z"}]',
          200,
        );
      },
    );
    final change = (await api.memberAudit('p1', limit: 100)).single;
    expect((change.id, change.actor, change.action, change.target, change.role), (7, 'a', 'ROLE_CHANGED', 'b', 'VIEWER'));
  });

  for (final (lang, title, action, role) in [
    ('ru', 'Изменения в команде', 'Роль изменена', 'Роль: Менеджер'),
    ('kk', 'Командадағы өзгерістер', 'Рөл өзгертілді', 'Рөлі: Менеджер'),
    ('en', 'Membership changes', 'Role changed', 'Role: Manager'),
  ]) {
    testWidgets('lists who, what and when in $lang', (t) async {
      final api = AuditCompanies();
      await _pump(t, api, lang: lang);
      await t.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      expect(find.text(action), findsOneWidget);
      expect(find.text(role), findsOneWidget);
      expect(find.text('27.12.2026, 09:30'), findsOneWidget);
      expect(find.textContaining('f3b1c2d4-owner'), findsNWidgets(3));
      expect(find.textContaining('5e4d3c2b-invite'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('scrolling away and back does not reload the history', (t) async {
    final api = AuditCompanies();
    await _pump(t, api);
    await t.binding.setSurfaceSize(const Size(420, 300));
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView), const Offset(0, -2000));
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView), const Offset(0, 2000));
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView), const Offset(0, -2000));
    await t.pumpAndSettle();
    expect(api.auditCalls, 1);
  });

  testWidgets('loading, then an empty history', (t) async {
    final api = AuditCompanies()
      ..changes = []
      ..gate = Completer<void>();
    await _pump(t, api);
    await t.pump();
    expect(find.byType(ZSkeleton), findsWidgets);
    api.gate!.complete();
    await t.pumpAndSettle();
    expect(find.text('Изменений пока не было'), findsOneWidget);
  });

  testWidgets('error states the reason and retry reloads', (t) async {
    final api = AuditCompanies()..failure = const ControlApiException(403, 'forbidden');
    await _pump(t, api);
    await t.pumpAndSettle();
    expect(find.byType(ZErrorState), findsOneWidget);
    expect(find.text('Роль изменена'), findsNothing);
    api.failure = null;
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.text('Роль изменена'), findsOneWidget);
  });

  testWidgets('without AUDIT_READ there is no section and no request', (t) async {
    final api = AuditCompanies();
    await _pump(t, api, perms: {'CLIENTS_READ'});
    await t.pumpAndSettle();
    expect(find.byKey(const Key('company-card')), findsOneWidget);
    expect(find.byKey(const Key('member-audit')), findsNothing);
    expect(api.auditCalls, 0);
  });

  testWidgets('capture', (t) async {
    final access = await _access({'AUDIT_READ'});
    for (final (name, lang, mode) in [
      ('audit-ru-light', 'ru', ThemeMode.light),
      ('audit-kk-dark', 'kk', ThemeMode.dark),
      ('audit-en-light', 'en', ThemeMode.light),
    ]) {
      await captureScreen(
        t,
        name,
        _card(access, AuditCompanies()),
        logical: const Size(390, 1100),
        locale: Locale(lang),
        mode: mode,
      );
    }
  }, skip: !shotsEnabled);
}
