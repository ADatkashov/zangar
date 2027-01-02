import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/disputes/models.dart';

import 'support/admin_fakes.dart';

Future<FakeAdmin> open(WidgetTester t, {Size size = const Size(1400, 900), String locale = 'ru', Brightness brightness = Brightness.light, FakeAdmin? admin}) async {
  final api = admin ?? FakeAdmin();
  await pumpShell(t, makeAccess(admin: api), size: size, locale: locale, brightness: brightness);
  await go(t, 'tab-admins');
  return api;
}

void main() {
  testWidgets('wide: operator table with role and status badges, actions sit in the panel, no export', (t) async {
    await open(t);
    expect(find.byKey(const Key('operators-table')), findsOneWidget);
    expect(find.text('Aigerim Support'), findsOneWidget);
    expect(find.text('Супер-администратор'), findsWidgets);
    expect(find.text('Неактивен'), findsOneWidget);
    expect(find.byKey(const Key('op-menu-s-2')), findsNothing);
    expect(find.byKey(const Key('admin-export')), findsNothing);
    await t.tap(find.byKey(const Key('op-me-1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('op-panel-role')), findsNothing); // self
    expect(find.text('Это вы'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('phone: flat operator rows only, the row opens the actions', (t) async {
    await open(t, size: const Size(390, 800));
    expect(find.byKey(const Key('operators-table')), findsNothing);
    expect(find.byKey(const Key('admin-invite')), findsNothing);
    expect(find.byKey(const Key('admin-search')), findsNothing);
    expect(find.byKey(const Key('admin-tab-audit')), findsNothing);
    await t.tap(find.byKey(const Key('op-s-2')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('op-role-s-2')), findsOneWidget);
    expect(find.byKey(const Key('op-toggle-s-2')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('KK and dark theme render without overflow', (t) async {
    await open(t, size: const Size(390, 800), locale: 'kk', brightness: Brightness.dark);
    expect(find.text('Операторлар'), findsOneWidget);
    expect(find.text('Бас әкімші'), findsWidgets);
    expect(t.takeException(), isNull);
  });

  testWidgets('role filter and search reach the server', (t) async {
    final api = await open(t);
    await t.enterText(find.byKey(const Key('admin-search')), 'aig');
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    expect(api.listQueries.last['q'], 'aig');
    expect(find.byKey(const Key('op-s-2')), findsOneWidget);
    expect(find.byKey(const Key('op-me-1')), findsNothing);
    await t.enterText(find.byKey(const Key('admin-search')), 'zzz');
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    expect(find.text('По этим условиям ничего не найдено'), findsOneWidget);
  });

  testWidgets('list failure shows localized error with Retry; 403 has no Retry', (t) async {
    final api = FakeAdmin()..listError = const ControlApiException(500, 'http_500');
    await open(t, admin: api);
    expect(find.byKey(const Key('load-error')), findsOneWidget);
    api.listError = null;
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('op-s-2')), findsOneWidget);
    api.listError = forbidden;
    await t.tap(find.byKey(const Key('admin-tab-audit')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('admin-tab-operators')));
    await t.pumpAndSettle();
    expect(find.text('Недостаточно прав для этого действия'), findsOneWidget);
    expect(find.text('Повторить'), findsNothing);
  });

  testWidgets('invite: validation, success reloads the list', (t) async {
    final api = await open(t);
    await t.tap(find.byKey(const Key('admin-invite')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('invite-submit')));
    await t.pumpAndSettle();
    expect(find.text('Обязательное поле'), findsNWidgets(2));
    expect(api.calls, isEmpty);
    await t.enterText(find.byKey(const Key('invite-subject')), ' kc-777 ');
    await t.enterText(find.byKey(const Key('invite-name')), 'Новый Оператор');
    await t.tap(find.byKey(const Key('invite-submit')));
    await t.pumpAndSettle();
    expect(api.calls.single, 'invite:kc-777:Новый Оператор:support'); // trimmed
    expect(find.byKey(const Key('invite-subject')), findsNothing); // form closed
    expect(find.text('Новый Оператор'), findsOneWidget); // list reloaded
  });

  testWidgets('invite errors map to RU messages (409 operator_exists, 409 bootstrap_subject, 422)', (t) async {
    final api = await open(t);
    await t.tap(find.byKey(const Key('admin-invite')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('invite-subject')), 'kc-1');
    await t.enterText(find.byKey(const Key('invite-name')), 'X');
    final cases = {
      const ControlApiException(409, 'operator_exists'): 'Этот пользователь уже администратор: измените роль или активируйте его',
      const ControlApiException(409, 'bootstrap_subject'): 'Системный администратор управляется конфигурацией развёртывания',
      const ControlApiException(422, 'validation_failed'): 'Проверьте введённые данные',
      const ControlApiException(403, 'forbidden'): 'Недостаточно прав для этого действия',
    };
    for (final e in cases.entries) {
      api.writeError = e.key;
      await t.tap(find.byKey(const Key('invite-submit')));
      await t.pumpAndSettle();
      expect(find.text(e.value), findsOneWidget, reason: e.key.code);
    }
    expect(find.byKey(const Key('invite-subject')), findsOneWidget); // stays open, input kept
  });

  testWidgets('invite form: Back on unsaved input asks first (UnsavedChangesGuard)', (t) async {
    await open(t);
    await t.tap(find.byKey(const Key('admin-invite')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('invite-subject')), 'abc');
    await t.pump();
    await t.tap(find.byKey(const Key('form-back')));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.byKey(const Key('invite-subject')), findsOneWidget);
  });

  testWidgets('invite form: Back without input closes immediately', (t) async {
    await open(t);
    await t.tap(find.byKey(const Key('admin-invite')));
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('invite-subject')), findsNothing);
    expect(find.byKey(const Key('admin-operators')), findsOneWidget);
  });

  testWidgets('change role sends role and reason, then reloads', (t) async {
    final api = await open(t);
    await t.tap(find.byKey(const Key('op-s-2')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('op-panel-role')));
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(find.byKey(const Key('role-confirm'))).onPressed, isNull); // unchanged role
    await t.tap(find.byKey(const Key('role-field')));
    await t.pumpAndSettle();
    await t.tap(find.text('Финансы').last);
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('reason-field')), 'перевод');
    await t.tap(find.byKey(const Key('role-confirm')));
    await t.pumpAndSettle();
    expect(api.calls.single, 'role:s-2:finance:перевод');
    expect(find.text('Роль изменена'), findsOneWidget);
  });

  testWidgets('deactivate asks for confirmation with a reason; cancel changes nothing', (t) async {
    final api = await open(t);
    await t.tap(find.byKey(const Key('op-s-2')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('op-panel-toggle')));
    await t.pumpAndSettle();
    expect(find.textContaining('Деактивировать Aigerim Support?'), findsOneWidget);
    await t.tap(find.text('Отмена'));
    await t.pumpAndSettle();
    expect(api.calls, isEmpty);
    await t.tap(find.byKey(const Key('op-s-2')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('op-panel-toggle')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('reason-field')), 'увольнение');
    await t.tap(find.byKey(const Key('reason-confirm')));
    await t.pumpAndSettle();
    expect(api.calls.single, 'deactivate:s-2:увольнение');
    expect(find.text('Администратор деактивирован'), findsOneWidget);
  });

  testWidgets('activate an inactive operator; conflicting state shows the message and reloads', (t) async {
    final api = await open(t);
    await t.tap(find.byKey(const Key('op-s-3')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('op-panel-toggle')));
    await t.pumpAndSettle();
    api.writeError = const ControlApiException(409, 'last_super_admin');
    await t.tap(find.byKey(const Key('reason-confirm')));
    await t.pumpAndSettle();
    expect(find.text('Должен остаться хотя бы один активный супер-администратор'), findsOneWidget);
    api.writeError = null;
    await t.pump(const Duration(seconds: 5));
    await t.tap(find.byKey(const Key('op-s-3')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('op-panel-toggle')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('reason-confirm')));
    await t.pumpAndSettle();
    expect(api.calls.last, 'activate:s-3:');
  });

  testWidgets('audit log: rows, action filter, pagination', (t) async {
    final api = await open(t);
    await t.tap(find.byKey(const Key('admin-tab-audit')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('audit-table')), findsOneWidget);
    expect(find.byKey(const Key('paged-range')), findsOneWidget);
    expect(find.text('Показано 1–20 из 25'), findsOneWidget);
    await t.tap(find.byKey(const Key('paged-next')));
    await t.pumpAndSettle();
    expect(api.auditQueries.last['offset'], 20);
    expect(find.text('Показано 21–25 из 25'), findsOneWidget);
    await t.tap(find.byKey(const Key('audit-filter-action')));
    await t.pumpAndSettle();
    await t.tap(find.text('Клиент заблокирован').last);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('audit-apply')));
    await t.pumpAndSettle();
    expect(api.auditQueries.last['action'], 'client.blocked');
    expect(api.auditQueries.last['offset'], 0);
    expect(find.text('Записей нет'), findsOneWidget);
    await t.tap(find.byKey(const Key('audit-reset')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('audit-table')), findsOneWidget);
  });

  testWidgets('audit log: the changes history is filtered by object and can be left', (t) async {
    final api = await open(t);
    api.changes = [
      (id: 1, actorSubject: 'op-1', action: 'settings.orders', resourceId: 'platform', createdAt: DateTime.utc(2026, 12, 1)),
      (id: 2, actorSubject: 'op-2', action: 'service.moderated', resourceId: 'svc-9', createdAt: DateTime.utc(2026, 12, 2)),
    ];
    await t.tap(find.byKey(const Key('admin-tab-audit')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('audit-action-menu')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('audit-action-changes')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('change-1')), findsOneWidget);
    expect(find.byKey(const Key('change-2')), findsOneWidget);
    await t.enterText(find.byKey(const Key('changes-filter-resource')), 'svc-9');
    await t.tap(find.byKey(const Key('changes-apply')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('change-1')), findsNothing);
    expect(find.byKey(const Key('change-2')), findsOneWidget);
    await t.tap(find.byKey(const Key('audit-action-menu')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('audit-action-all')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('audit-table')), findsOneWidget);
  });

  testWidgets('audit log on compact width uses cards', (t) async {
    await open(t, size: const Size(620, 800));
    await t.tap(find.byKey(const Key('admin-tab-audit')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('audit-table')), findsNothing);
    expect(find.byKey(const Key('audit-25')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('security events are an honest absence, never fake data', (t) async {
    await open(t);
    expect(find.byKey(const Key('admin-tab-sessions')), findsNothing);
    await t.tap(find.byKey(const Key('admin-tab-security')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('admin-absent-security')), findsOneWidget);
    expect(find.byKey(const Key('admin-invite')), findsNothing);
  });
}
