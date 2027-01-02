import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/app.dart';
import 'package:zangar_business/beauty/beauty_kit.dart';
import 'package:zangar_business/beauty/booking_screen.dart';

import 'beauty_fake.dart';

const _card = Key('final-price');
const _edit = Key('final-price-edit');

Future<void> _open(WidgetTester t, FakeBeauty f, {String id = '1', String lang = 'ru'}) async {
  t.view.physicalSize = const Size(800, 2400);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    key: UniqueKey(),
    theme: businessLightTheme(),
    locale: Locale(lang),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: BookingScreen(api: f.api, id: id),
  ));
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, Key key) async {
  await t.ensureVisible(find.byKey(key));
  await t.pumpAndSettle();
  await t.tap(find.byKey(key));
  await t.pumpAndSettle();
}

FakeBeauty _visit(Map<String, Object?>? amounts, {String status = 'in_progress'}) => FakeBeauty()
  ..appointmentStatus = status
  ..finalPrice = amounts;

String? _text(WidgetTester t, String key) => t.widget<Text>(find.byKey(Key(key))).data;

void main() {
  testWidgets('a server without the final amount fields gets no step', (t) async {
    await _open(t, _visit(null));
    expect(find.byKey(const Key('act-complete')), findsOneWidget);
    expect(find.byKey(_card), findsNothing);
    expect(find.byKey(_edit), findsNothing);
  });

  testWidgets('a pending booking has no step', (t) async {
    await _open(t, _visit(FakeBeauty.amounts(), status: 'pending'));
    expect(find.byKey(_card), findsNothing);
  });

  testWidgets('the salon sends an amount of at least the booked price and can still complete', (t) async {
    final f = _visit(FakeBeauty.amounts());
    await _open(t, f);
    expect(find.widgetWithText(FilledButton, 'Завершить за ${money(9000)}'), findsOneWidget);
    expect(find.byKey(_card), findsNothing, reason: 'nothing was sent yet');
    await _tap(t, _edit);
    FilledButton send() => t.widget<FilledButton>(find.byKey(const Key('final-price-send')));
    expect(send().onPressed, isNull);
    await t.enterText(find.byKey(const Key('final-price-amount')), '8999');
    await t.pump();
    expect(send().onPressed, isNull);
    await t.enterText(find.byKey(const Key('final-price-amount')), '12000');
    await t.pump();
    await _tap(t, const Key('final-price-send'));
    expect(f.bodies['POST /partner/appointments/1/final-price'], {'amountTenge': 12000});
    expect(find.text('Ждём ответа клиента'), findsOneWidget);
    expect(_text(t, 'final-price-sent'), money(12000));
    expect(find.byKey(const Key('final-price-agreed')), findsNothing);
    expect(_text(t, 'booking-price'), 'от ${money(9000)}');
    expect(find.textContaining('действует ${money(9000)}'), findsOneWidget);
    await _tap(t, const Key('act-complete'));
    expect(f.log, contains('POST /partner/appointments/1/complete?expectedVersion=3'));
  });

  testWidgets('a refusal keeps the last agreed amount in force', (t) async {
    await _open(t, _visit(FakeBeauty.amounts(proposed: 14000, status: 'declined', agreed: 12000)));
    expect(find.text('Клиент не согласен'), findsOneWidget);
    expect(_text(t, 'final-price-sent'), money(14000));
    expect(_text(t, 'final-price-agreed'), money(12000));
    expect(_text(t, 'booking-price'), money(12000));
    expect(find.textContaining('Действует ${money(12000)}'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Завершить за ${money(12000)}'), findsOneWidget);
  });

  testWidgets('an accepted amount is the price', (t) async {
    await _open(t, _visit(FakeBeauty.amounts(proposed: 12000, status: 'accepted', agreed: 12000)));
    expect(find.text('Клиент подтвердил'), findsOneWidget);
    expect(find.byKey(const Key('final-price-sent')), findsNothing);
    expect(_text(t, 'booking-price'), money(12000));
  });

  testWidgets('before the start only a sent amount is shown, without an action', (t) async {
    await _open(t, _visit(FakeBeauty.amounts(), status: 'assigned'));
    expect(find.byKey(_card), findsNothing);
    expect(find.byKey(_edit), findsNothing);
    await _open(t, _visit(FakeBeauty.amounts(proposed: 12000, status: 'proposed'), status: 'assigned'));
    expect(find.byKey(_card), findsOneWidget);
    expect(find.byKey(_edit), findsNothing);
  });

  testWidgets('after completion the amount can no longer be changed', (t) async {
    await _open(t, _visit(FakeBeauty.amounts(proposed: 12000, status: 'proposed'), status: 'completed'));
    expect(find.text('Клиент не ответил'), findsOneWidget);
    expect(find.textContaining('действует ${money(9000)}'), findsOneWidget);
    expect(find.byKey(_edit), findsNothing);
  });

  testWidgets('a refused amount stays on the form and says why', (t) async {
    final f = _visit(FakeBeauty.amounts())..refusals['POST /partner/appointments/1/final-price'] = (409, 'invalid_state');
    await _open(t, f);
    await _tap(t, _edit);
    await t.enterText(find.byKey(const Key('final-price-amount')), '12000');
    await t.pump();
    await _tap(t, const Key('final-price-send'));
    expect(find.byKey(const Key('final-price-amount')), findsOneWidget);
    expect(find.text('Действие уже недоступно для этой записи.'), findsOneWidget);
  });

  testWidgets('the step is worded in Kazakh and English', (t) async {
    for (final (lang, label) in [('kk', 'Қорытынды соманы көрсету'), ('en', 'Set the final amount')]) {
      await _open(t, _visit(FakeBeauty.amounts()), lang: lang);
      expect(find.text(label), findsOneWidget);
    }
  });
}
