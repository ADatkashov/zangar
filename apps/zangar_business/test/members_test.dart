import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/order_completion_api.dart';
import 'package:zangar_business/access/partner_access.dart';
import 'package:zangar_business/orders/members_api.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/members_screen.dart';
import 'package:zangar_business/ui/team_screen.dart';

import 'business_screens_test.dart' show pumpScreen;
import 'members_fixtures.dart';
import 'order_fixtures.dart' show FakeApi, erlan;

Widget _screen(FakeMembersApi api, {PartnerPermissions permissions = ownerPermissions}) =>
    PartnerAccessScope(permissions: permissions, child: MembersScreen(members: api, orders: api));

Future<void> _ask(WidgetTester t, String id) async {
  await t.tap(find.byKey(Key('member-remove-$id')));
  await t.pumpAndSettle();
}

Future<void> _confirm(WidgetTester t) async {
  await t.tap(find.byKey(const Key('member-remove-confirm')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('owner sees remove on others only; self is marked', (t) async {
    await pumpScreen(t, _screen(FakeMembersApi()));
    expect(find.byKey(const Key('member-remove-owner-1')), findsNothing);
    expect(find.byKey(const Key('member-remove-staff-1')), findsOneWidget);
    expect(find.byKey(const Key('member-remove-manager-1')), findsOneWidget);
    expect(find.text('Аккаунт без карточки мастера (вы)'), findsOneWidget);
    expect(find.text('Ерлан'), findsOneWidget);
  });

  testWidgets('no refresh button: pulling the list reads the members again', (t) async {
    final api = FakeMembersApi();
    await pumpScreen(t, _screen(api));
    expect(find.byIcon(Icons.refresh), findsNothing);
    expect(find.byIcon(Icons.delete_outline), findsNWidgets(2));
    await t.fling(find.byType(RefreshIndicator), const Offset(0, 400), 1000);
    await t.pumpAndSettle();
    expect(api.loads, 2);
  });

  testWidgets('no remove action without MEMBERS_MANAGE or with unknown permissions', (t) async {
    for (final permissions in const [
      PartnerPermissions('MANAGER', {'MEMBERS_INVITE_LOW'}),
      PartnerPermissions.open,
    ]) {
      await pumpScreen(t, _screen(FakeMembersApi(), permissions: permissions));
      expect(find.byKey(const Key('member-staff-1')), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
    }
  });

  testWidgets('cancel sends nothing', (t) async {
    final api = FakeMembersApi();
    await pumpScreen(t, _screen(api));
    await _ask(t, 'staff-1');
    await t.tap(find.byKey(const Key('member-remove-cancel')));
    await t.pumpAndSettle();
    expect(api.removed, isEmpty);
    expect(t.widget<IconButton>(find.byKey(const Key('member-remove-staff-1'))).onPressed, isNotNull);
  });

  testWidgets('confirm removes once, blocks other removals meanwhile and refreshes', (t) async {
    final api = FakeMembersApi()..removalGate = Completer<void>();
    await pumpScreen(t, _screen(api));
    await _ask(t, 'staff-1');
    await t.tap(find.byKey(const Key('member-remove-confirm')));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('member-remove-staff-1')), findsNothing);
    expect(t.widget<IconButton>(find.byKey(const Key('member-remove-manager-1'))).onPressed, isNull);
    api.removalGate!.complete();
    await t.pumpAndSettle();
    expect(api.removed, ['staff-1']);
    expect(api.loads, 2);
    expect(find.byKey(const Key('member-staff-1')), findsNothing);
    expect(find.text('Участник удалён из компании'), findsOneWidget);
  });

  final failures = <String, (Object, String)>{
    'last_owner': (const OrdersApiException(409, 'last_owner'), 'Нельзя удалить последнего владельца компании.'),
    'self': (const OrdersApiException(409, 'self_removal_forbidden'), 'Нельзя удалить самого себя.'),
    'not found': (const OrdersApiException(404, 'member_not_found'), 'Участник не найден: возможно, его уже удалили.'),
    'role': (const OrdersApiException(403, 'insufficient_role'), 'Ваша роль не позволяет удалять участников.'),
    'not partner': (const OrdersApiException(403, 'not_a_partner'), 'Ваш аккаунт больше не состоит в компании.'),
    'rate': (const OrdersApiException(429, 'rate_limited'), 'Слишком много запросов. Повторите через минуту.'),
    'session': (const OrdersApiException(401, 'unauthorized'), 'Сессия истекла. Войдите снова.'),
    'other refusal': (const OrdersApiException(400, 'validation_failed'), 'Сервер отклонил удаление.'),
    'server error': (const OrdersApiException(502, 'http_502'), 'Не удалось получить ответ сервера. Проверьте по списку, удалён ли участник.'),
    'network': (http.ClientException('offline'), 'Не удалось получить ответ сервера. Проверьте по списку, удалён ли участник.'),
  };
  for (final MapEntry(:key, value: (error, message)) in failures.entries) {
    testWidgets('failure $key is explained and the list is re-read', (t) async {
      final api = FakeMembersApi()..removeError = error;
      await pumpScreen(t, _screen(api));
      await _ask(t, 'staff-1');
      await _confirm(t);
      expect(find.text(message), findsOneWidget);
      expect(api.loads, 2);
      expect(t.widget<IconButton>(find.byKey(const Key('member-remove-staff-1'))).onPressed, isNotNull);
    });
  }

  testWidgets('a failed re-read drops the stale list and offers retry', (t) async {
    final api = FakeMembersApi();
    await pumpScreen(t, _screen(api));
    api.loadError = const OrdersApiException(403, 'insufficient_role');
    await _ask(t, 'staff-1');
    await _confirm(t);
    expect(find.byKey(const Key('member-manager-1')), findsNothing);
    expect(find.text('Ваша роль не позволяет смотреть участников компании.'), findsOneWidget);
    api.loadError = null;
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('member-manager-1')), findsOneWidget);
  });

  testWidgets('KK and EN on a small phone at 200 % text', (t) async {
    for (final (lang, title) in [('kk', 'Мүшені шығару керек пе?'), ('en', 'Remove this member?')]) {
      await pumpScreen(t, _screen(FakeMembersApi()), lang: lang, size: const Size(320, 640), textScale: 2, brightness: Brightness.dark);
      await t.scrollUntilVisible(find.byKey(const Key('member-remove-staff-1')), 120);
      await t.pumpAndSettle();
      await _ask(t, 'staff-1');
      expect(find.text(title), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.tap(find.byKey(const Key('member-remove-cancel')));
      await t.pumpAndSettle();
    }
  });

  testWidgets('the team offers members only to roles that may list them', (t) async {
    Future<bool> offered(FakeApi api, PartnerPermissions permissions) async {
      await pumpScreen(t, PartnerAccessScope(permissions: permissions, child: TeamScreen(key: UniqueKey(), api: api)));
      await t.pumpAndSettle();
      final found = find.byKey(const Key('team-members-row')).evaluate().isNotEmpty;
      return found;
    }

    expect(await offered(FakeMembersApi(), ownerPermissions), isTrue);
    expect(await offered(FakeMembersApi(), const PartnerPermissions('STAFF', {'OFFERS_READ'})), isFalse);
    expect(await offered(FakeApi([], team: [erlan]), ownerPermissions), isFalse);
  });

  test('HTTP client lists, deletes with 204 and surfaces the server code', () async {
    final seen = <String>[];
    var deleteStatus = 204;
    final api = CompletableOrdersApi(
      baseUrl: 'http://x',
      readSelfId: () => 'owner-1',
      send: (build) async {
        final r = build() as http.Request;
        seen.add('${r.method} ${r.url.path}');
        if (r.method == 'GET') {
          return http.Response('[{"id":"a","role":"STAFF","joinedAt":"2026-12-01T10:00:00+05:00","specialistId":null}]', 200);
        }
        return deleteStatus == 204 ? http.Response('', 204) : http.Response('{"code":"last_owner"}', deleteStatus);
      },
    );
    final MembersApi members = api;
    expect(members.selfId, 'owner-1');
    expect((await members.members()).single.role, 'STAFF');
    await members.removeMember('a');
    deleteStatus = 409;
    await expectLater(members.removeMember('a'), throwsA(isA<OrdersApiException>().having((e) => e.code, 'code', 'last_owner')));
    expect(seen, ['GET /api/v1/partner/members', 'DELETE /api/v1/partner/members/a', 'DELETE /api/v1/partner/members/a']);
  });
}
