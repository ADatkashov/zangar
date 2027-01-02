import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_control/beauty/beauty_domain.dart';
import 'package:zangar_control/shell/control_section.dart';

import 'beauty_test.dart' show beautyShell, openBeauty, tapKey;
import 'support/beauty_fake.dart';

Future<void> openBlocked(WidgetTester t) async {
  await openBeauty(t);
  if (find.byKey(const Key('tab-clients')).evaluate().isEmpty) await tapKey(t, 'tab-more');
  await tapKey(t, 'tab-clients');
}

bool confirmEnabled(WidgetTester t) =>
    t.widget<FilledButton>(find.byKey(const Key('beauty-block-confirm'))).onPressed != null;

Future<void> type(WidgetTester t, String key, String text) async {
  await t.enterText(find.byKey(Key(key)), text);
  await t.pump();
}

void main() {
  test('only an operator who may block clients gets the section', () async {
    for (final (permissions, covered) in [
      (['CLIENTS_BLOCK'], true),
      (['ORDERS_READ', 'CATALOG_WRITE', 'ADMINS_MANAGE'], false),
    ]) {
      final domain = BeautyDomain(FakeBeauty(permissions: permissions).api);
      await domain.load();
      expect(domain.covers(ControlSection.clients), covered, reason: '$permissions');
    }
  });

  testWidgets('without the permission there is no entry and the list is never asked for', (t) async {
    final fake = FakeBeauty(permissions: const ['ORDERS_READ']);
    await beautyShell(t, fake);
    await openBeauty(t);
    expect(find.byKey(const Key('tab-clients')), findsNothing);
    expect(fake.calls.where((c) => c.$2.path.contains('/control/clients')), isEmpty);
  });

  for (final size in const [Size(390, 844), Size(1440, 900)]) {
    testWidgets('block needs an ID and a reason, then shows in the list at ${size.width}', (t) async {
      final fake = FakeBeauty(rows: false);
      await beautyShell(t, fake, size: size);
      await openBlocked(t);
      expect(find.byKey(const Key('beauty-empty')), findsOneWidget);

      await tapKey(t, 'beauty-block-new');
      expect(confirmEnabled(t), isFalse);
      await type(t, 'beauty-block-subject', 'client-7');
      await type(t, 'beauty-block-reason', '   ');
      expect(confirmEnabled(t), isFalse);
      await type(t, 'beauty-block-reason', ' No shows ');
      await type(t, 'beauty-block-subject', 'a/b');
      expect(confirmEnabled(t), isFalse);
      expect(fake.writes, isEmpty);

      await type(t, 'beauty-block-subject', ' client-7 ');
      await tapKey(t, 'beauty-block-confirm');
      expect(fake.writes, ['POST /api/v1/control/clients/client-7/block']);
      expect(fake.calls.firstWhere((c) => c.$1 == 'POST').$3, {'reason': 'No shows'});
      expect(find.text('Клиент заблокирован'), findsOneWidget);
      expect(find.byKey(const Key('beauty-blocked-client-7')), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('unblock asks first; giving up sends nothing', (t) async {
    final fake = FakeBeauty();
    await beautyShell(t, fake);
    await openBlocked(t);
    await tapKey(t, 'beauty-unblock-client-1');
    await tapKey(t, 'beauty-block-cancel');
    expect(fake.writes, isEmpty);
    await tapKey(t, 'beauty-unblock-client-1');
    await tapKey(t, 'beauty-block-confirm');
    expect(fake.writes, ['POST /api/v1/control/clients/client-1/unblock']);
    expect(find.byKey(const Key('beauty-blocked-client-1')), findsNothing);
    expect(find.text('Клиент разблокирован'), findsOneWidget);
  });

  testWidgets('blocking a blocked client says the earlier reason stays', (t) async {
    final fake = FakeBeauty();
    await beautyShell(t, fake);
    await openBlocked(t);
    await tapKey(t, 'beauty-block-new');
    await type(t, 'beauty-block-subject', 'client-1');
    await type(t, 'beauty-block-reason', 'Another reason');
    await tapKey(t, 'beauty-block-confirm');
    expect(find.text('Клиент уже был заблокирован, прежняя причина сохранена'), findsOneWidget);
    expect(find.text('Test reason'), findsOneWidget);
  });

  testWidgets('a refusal stays in the dialog with what was typed', (t) async {
    final fake = FakeBeauty();
    await beautyShell(t, fake);
    await openBlocked(t);
    await tapKey(t, 'beauty-block-new');
    await type(t, 'beauty-block-subject', 'nobody');
    await type(t, 'beauty-block-reason', 'Reason');
    for (final (refusal, message) in const [
      ((404, 'client_not_found'), 'В «Красоте» нет клиента с таким ID'),
      ((409, 'operator_subject'), 'Аккаунт оператора нельзя заблокировать как клиента'),
      ((403, 'forbidden'), 'Недостаточно прав'),
    ]) {
      fake.refuse = refusal;
      await tapKey(t, 'beauty-block-confirm');
      expect(find.text(message), findsOneWidget);
      expect(find.text('nobody'), findsOneWidget);
    }
  });

  testWidgets('an erased reason is explained', (t) async {
    final fake = FakeBeauty();
    fake.blocked['client-1'] = 'erased';
    await beautyShell(t, fake);
    await openBlocked(t);
    expect(find.text('Причина удалена вместе с аккаунтом'), findsOneWidget);
  });

  test('the list is read through the real client', () async {
    final page = await FakeBeauty().api.blockedClients();
    expect(page.items.single, isA<ControlClientBlock>().having((b) => b.reason, 'reason', 'Test reason'));
  });
}
