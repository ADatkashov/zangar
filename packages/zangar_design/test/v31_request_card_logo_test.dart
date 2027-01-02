import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

Widget _host(Widget child, {double width = 350, double scale = 1, Brightness brightness = Brightness.light}) =>
    MaterialApp(
      theme: zangarV31Theme(ZV31Family.work, brightness),
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: SingleChildScrollView(
            child: Center(
              child: SizedBox(width: width, child: child),
            ),
          ),
        ),
      ),
    );

ZV31RequestCard _card(List<String> taps, {bool urgent = false}) => ZV31RequestCard(
  urgent: urgent,
  deadline: const ZV31StatusTag('Осталось 24 мин', tone: ZV31Tone.warning),
  kind: 'Новая заявка',
  title: 'Замена смесителя',
  price: '8 000 ₸',
  meta: 'Сегодня 14:00 · Бостандыкский р-н · Алия К.',
  suggestion: 'Ерлан С. свободен в это время',
  secondary: OutlinedButton(onPressed: () => taps.add('no'), child: const Text('Отклонить')),
  primary: FilledButton(onPressed: () => taps.add('yes'), child: const Text('Принять')),
);

void main() {
  testWidgets('the request card puts decline beside accept and both answer', (tester) async {
    final taps = <String>[];
    await tester.pumpWidget(_host(_card(taps), width: 390));
    final no = tester.getRect(find.byType(OutlinedButton));
    final yes = tester.getRect(find.byType(FilledButton));
    expect(no.center.dy, yes.center.dy);
    expect(no.width, greaterThanOrEqualTo(120));
    expect(yes.width, greaterThanOrEqualTo(no.width));
    expect(no.height, 48);
    await tester.tap(find.text('Отклонить'));
    await tester.tap(find.text('Принять'));
    expect(taps, ['no', 'yes']);
  });

  testWidgets('at 200 % text on a narrow phone the request card stacks and does not overflow', (tester) async {
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(_host(_card([], urgent: true), width: 280, scale: 2, brightness: brightness));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.getTopLeft(find.byType(FilledButton)).dy,
        lessThan(tester.getTopLeft(find.byType(OutlinedButton)).dy),
      );
    }
  });

  testWidgets('each app has its lockup, announced as one name, and it shrinks in a narrow space', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final (app, label) in [
      (ZV31App.client, 'ZANGAR'),
      (ZV31App.business, 'ZANGAR Business'),
      (ZV31App.pro, 'ZANGAR Pro'),
      (ZV31App.control, 'ZANGAR Control'),
    ]) {
      await tester.pumpWidget(_host(ZV31Logo(app: app), width: 100));
      expect(find.bySemanticsLabel(label), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    semantics.dispose();
  });
}
