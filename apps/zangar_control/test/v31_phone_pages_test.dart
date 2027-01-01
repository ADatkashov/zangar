import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/admin_fakes.dart' show setView;
import 'support/phone_pages.dart';

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)).first);
  await t.tap(find.byKey(Key(key)).first);
  await t.pumpAndSettle();
}

Future<void> _phone(WidgetTester t, {ProblemPage? page}) async {
  await setView(t, const Size(390, 844));
  await t.pumpWidget(MaterialApp(
    locale: const Locale('ru'),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: phoneShell(ordersPage: page),
  ));
  await t.pumpAndSettle();
}

Future<void> _open(WidgetTester t, String screen) async {
  for (final key in ['tab-more', 'tab-settings', 'set-open-$screen']) {
    await _tap(t, key);
  }
}

String _title(WidgetTester t) => t.widget<Text>(find.byKey(const Key('shell-title'))).data!;

void main() {
  testWidgets('pushed settings screens keep the phone title, bell and tabs, without a back app bar', (t) async {
    await _phone(t);
    for (final (screen, title) in [
      ('notifications', 'Каналы уведомлений'),
      ('integrations', 'Интеграции'),
      ('maintenance', 'Обслуживание'),
    ]) {
      await _open(t, screen);
      expect(_title(t), title);
      expect(find.byType(BackButton), findsNothing);
      expect(find.byKey(const Key('header-bell')), findsOneWidget);
      // A tab leaves the screen for its section.
      await _tap(t, 'tab-queues');
      expect(_title(t), 'Проблемные');
    }
  });

  testWidgets('a bottom tab asks before it drops a maintenance draft', (t) async {
    await _phone(t);
    await _open(t, 'maintenance');
    expect(find.byKey(const Key('mt-switch')), findsNothing);
    await _tap(t, 'mt-row-mode');
    await _tap(t, 'mt-switch');
    await _tap(t, 'tab-queues');
    await _tap(t, 'unsaved-stay');
    expect(_title(t), 'Обслуживание');
    await _tap(t, 'tab-queues');
    await _tap(t, 'unsaved-discard');
    expect(_title(t), 'Проблемные');
  });

  testWidgets('the event center keeps the phone title, bell and tabs', (t) async {
    await _phone(t);
    for (final key in ['tab-more', 'tab-indicators', 'open-events']) {
      await _tap(t, key);
    }
    expect(_title(t), 'Центр событий');
    expect(find.byType(BackButton), findsNothing);
    expect(find.byKey(const Key('header-bell')), findsOneWidget);
    expect(find.byKey(const Key('ev-e1')), findsOneWidget);
    await _tap(t, 'tab-queues');
    expect(_title(t), 'Проблемные');
  });

  testWidgets('phone problem queue: age only for an overdue visit, no pager for one page, search on demand', (t) async {
    final page = ProblemPage();
    await _phone(t, page: page);
    await _tap(t, 'tab-queues');
    expect(find.text('Все'), findsOneWidget);
    expect(find.byKey(const Key('order-age-o0')), findsOneWidget);
    expect(find.byKey(const Key('order-age-o1')), findsNothing);
    expect(find.byKey(const Key('orders-next')), findsNothing);
    expect(find.byKey(const Key('orders-search')), findsNothing);
    await _tap(t, 'queue-more');
    await _tap(t, 'problems-search-toggle');
    await t.enterText(find.byKey(const Key('orders-search')), 'Алия');
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    expect(page.calls.last, 'true:null:Алия:1:10');
    await _tap(t, 'problems-all');
    expect(page.calls.last, 'true:null::1:10');
  });

  testWidgets('a long phone problem queue pages at the end of the list', (t) async {
    final page = ProblemPage(total: 25);
    await _phone(t, page: page);
    await _tap(t, 'tab-queues');
    await _tap(t, 'orders-next');
    expect(page.calls.last, 'true:null::2:10');
  });
}
