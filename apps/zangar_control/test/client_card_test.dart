import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/disputes/models.dart';

import 'support/admin_fakes.dart';

Future<FakeDirectory> openList(WidgetTester t, {Set<String> perms = allAdminPerms, FakeDirectory? dir, Size size = const Size(1400, 900), String locale = 'ru', Brightness brightness = Brightness.light}) async {
  final directory = dir ?? FakeDirectory();
  await pumpShell(t, makeAccess(admin: FakeAdmin(perms: perms), directory: directory), size: size, locale: locale, brightness: brightness);
  await go(t, 'tab-clients');
  return directory;
}

Future<void> openCard(WidgetTester t) async {
  await t.tap(find.byKey(const Key('client-u1')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('client row opens the card: overview counters, no phone or e-mail', (t) async {
    final dir = await openList(t);
    await openCard(t);
    expect(dir.calls, contains('overview:u1'));
    // 127:248958: the top bar names the client and the page draws no second heading.
    expect(t.widget<Text>(find.byKey(const Key('shell-title'))).data, isNot('Клиенты'));
    expect(find.byKey(const Key('card-name')), findsNothing);
    expect(find.byKey(const Key('cd-orders')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('cd-orders')), matching: find.text('3')), findsOneWidget);
    expect(find.text('Завершён'), findsOneWidget); // orders by status
    expect(find.byKey(const Key('cd-privacy')), findsOneWidget);
    expect(find.byKey(const Key('client-block')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('phone (127:252051): rows, last orders, reviews behind More, block after the content', (t) async {
    await openList(t, size: const Size(390, 900));
    await openCard(t);
    expect(find.byKey(const Key('cd-by-status')), findsNothing);
    expect(find.byKey(const Key('client-block')), findsOneWidget);
    expect(find.byKey(const Key('card-tab-reviews')), findsNothing);
    await t.ensureVisible(find.byKey(const Key('card-tab-more')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('card-tab-more')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('card-tab-reviews')));
    await t.pumpAndSettle();
    expect(find.text('Хорошо'), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('card-tab-overview')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('card-tab-overview')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.textContaining('№Z-100'));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('№Z-100'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('client-overview')), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('tabs: orders, addresses, reviews, disputes show service data', (t) async {
    await openList(t);
    await openCard(t);
    await t.tap(find.byKey(const Key('card-tab-orders')));
    await t.pumpAndSettle();
    expect(find.text('Z-100'), findsOneWidget);
    expect(find.textContaining('от 12'), findsOneWidget);
    await t.tap(find.byKey(const Key('card-tab-addresses')));
    await t.pumpAndSettle();
    expect(find.textContaining('Абая 10'), findsOneWidget);
    await t.tap(find.byKey(const Key('card-tab-reviews')));
    await t.pumpAndSettle();
    expect(find.text('Хорошо'), findsOneWidget);
    await t.tap(find.byKey(const Key('card-tab-disputes')));
    await t.pumpAndSettle();
    expect(find.text('Не пришёл'), findsOneWidget);
    expect(find.text('Открыт'), findsOneWidget);
  });

  testWidgets('addresses 403 is a "no permission" state, not an error with retry', (t) async {
    final dir = FakeDirectory()..addressesError = forbidden;
    await openList(t, dir: dir);
    await openCard(t);
    await t.tap(find.byKey(const Key('card-tab-addresses')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('load-forbidden')), findsOneWidget);
    expect(find.text('Нет прав на просмотр адресов'), findsOneWidget);
    expect(find.text('Повторить'), findsNothing);
  });

  testWidgets('without CLIENTS_ADDRESSES_READ the addresses tab is not rendered', (t) async {
    await openList(t, perms: {'CLIENTS_READ', 'CLIENTS_BLOCK'});
    await openCard(t);
    expect(find.byKey(const Key('card-tab-addresses')), findsNothing);
    expect(find.byKey(const Key('card-tab-orders')), findsOneWidget);
  });

  testWidgets('without CLIENTS_BLOCK there is no block button', (t) async {
    await openList(t, perms: {'CLIENTS_READ'});
    await openCard(t);
    expect(find.byKey(const Key('client-block')), findsNothing);
    expect(find.byKey(const Key('client-unblock')), findsNothing);
  });

  testWidgets('block requires a reason, then the card and the list show the blocked indicator', (t) async {
    final dir = await openList(t);
    await openCard(t);
    await t.tap(find.byKey(const Key('client-block')));
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(find.byKey(const Key('trust-confirm'))).onPressed, isNull);
    await t.enterText(find.byKey(const Key('trust-reason')), '   ');
    await t.pump();
    expect(t.widget<FilledButton>(find.byKey(const Key('trust-confirm'))).onPressed, isNull);
    await t.enterText(find.byKey(const Key('trust-reason')), 'мошенничество');
    await t.pump();
    await t.tap(find.byKey(const Key('trust-confirm')));
    await t.pumpAndSettle();
    expect(dir.calls, contains('block:u1:мошенничество'));
    expect(find.byKey(const Key('card-blocked')), findsOneWidget);
    expect(find.byKey(const Key('cd-block-info')), findsOneWidget);
    expect(find.text('Причина: мошенничество'), findsOneWidget);
    expect(find.byKey(const Key('client-unblock')), findsOneWidget);
    await t.tap(find.byKey(const Key('card-back')));
    await t.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('client-u1')), matching: find.text('Заблокирован')), findsOneWidget);
  });

  testWidgets('unblock confirms with a mandatory reason, removes the indicator', (t) async {
    final dir = FakeDirectory()
      ..current = (reason: 'спам', blockedAt: DateTime.utc(2026, 12, 20), blockedBy: 'me-1')
      ..blockedSubjects = {'u1'};
    await openList(t, dir: dir);
    expect(find.descendant(of: find.byKey(const Key('client-u1')), matching: find.text('Заблокирован')), findsOneWidget);
    await openCard(t);
    await t.tap(find.byKey(const Key('client-unblock')));
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(find.byKey(const Key('reason-confirm'))).onPressed, isNull);
    await t.enterText(find.byKey(const Key('reason-field')), 'разобрались');
    await t.pump();
    await t.tap(find.byKey(const Key('reason-confirm')));
    await t.pumpAndSettle();
    expect(dir.calls, contains('unblock:u1:разобрались'));
    expect(find.byKey(const Key('card-blocked')), findsNothing);
    await t.tap(find.byKey(const Key('card-back')));
    await t.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('client-u1')), matching: find.text('Заблокирован')), findsNothing);
  });

  testWidgets('block errors: 404 client_not_found, 409 operator_subject, 403 are explained', (t) async {
    final dir = await openList(t);
    await openCard(t);
    final cases = {
      const ControlApiException(404, 'client_not_found'): 'Клиент не найден',
      const ControlApiException(409, 'operator_subject'): 'Учётную запись оператора нельзя заблокировать как клиента',
      const ControlApiException(403, 'forbidden'): 'Недостаточно прав для этого действия',
    };
    for (final e in cases.entries) {
      dir.writeError = e.key;
      await t.tap(find.byKey(const Key('client-block')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('trust-reason')), 'x');
      await t.pump();
      await t.tap(find.byKey(const Key('trust-confirm')));
      await t.pumpAndSettle();
      expect(find.text(e.value), findsOneWidget, reason: e.key.code);
      await t.pump(const Duration(seconds: 5));
    }
    expect(find.byKey(const Key('card-blocked')), findsNothing);
  });

  testWidgets('overview failure: localized error with Retry that loads the card', (t) async {
    final dir = FakeDirectory()..overviewError = const ControlApiException(404, 'client_not_found');
    await openList(t, dir: dir);
    await openCard(t);
    expect(find.text('Клиент не найден'), findsOneWidget);
    expect(find.byKey(const Key('client-block')), findsNothing); // never a dead control
    dir.overviewError = null;
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('cd-orders')), findsOneWidget);
  });

  testWidgets('Back: in-app arrow and system Back return to the list inside the section', (t) async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      calls.add(c);
      return null;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await openList(t);
    await openCard(t);
    await t.tap(find.byKey(const Key('card-back')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('card-back')), findsNothing);
    expect(find.byKey(const Key('client-u1')), findsOneWidget);
    await openCard(t);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('card-back')), findsNothing);
    expect(find.byKey(const Key('client-u1')), findsOneWidget);
    expect(calls.any((c) => c.method == 'SystemNavigator.pop'), isFalse);
  });

  testWidgets('compact phone, KK and dark: card lays out without overflow', (t) async {
    await openList(t, size: const Size(390, 800), locale: 'kk', brightness: Brightness.dark);
    await openCard(t);
    expect(find.text('Шолу'), findsOneWidget);
    await t.tap(find.byKey(const Key('card-tab-orders')));
    await t.pumpAndSettle();
    expect(find.text('Z-100'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
