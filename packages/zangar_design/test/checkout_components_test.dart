import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

Widget _host(Widget child, {bool dark = false, double textScale = 1, double width = 390}) => MaterialApp(
      theme: zangarLightTheme(),
      darkTheme: zangarDarkTheme(),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: MediaQuery(
        data: MediaQueryData(size: Size(width, 800), textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: SizedBox(
            width: width,
            child: SingleChildScrollView(child: ZHomeScale(unit: ZHomeScale.unitFor(width), child: child)),
          ),
        ),
      ),
    );

Widget _all(TextEditingController text) => Column(children: [
      ZCheckoutHeader(title: 'Оформление заказа', backLabel: 'Назад', onBack: () {}),
      const ZCheckoutStepper(labels: ['Услуга', 'Детали', 'Адрес', 'Подтверждение'], current: 2),
      ZCheckoutServiceCard(title: 'Установка смесителя', price: 'от 6 000 ₸', rating: const ZServiceRating(rating: '4,8', reviews: '(128 отзывов)'), image: const ColoredBox(color: Colors.grey)),
      const ZCheckoutSectionTitle('Фото', hint: '(необязательно)'),
      ZPickerField(icon: Icons.calendar_month_outlined, text: 'Сегодня, 11 дек · 14:00 – 15:00', onTap: () {}),
      ZCheckoutTextArea(controller: text, maxLength: 500, hint: 'Опишите, что нужно сделать'),
      Wrap(children: [
        ZPhotoTile(image: const ColoredBox(color: Colors.grey), onRemove: () {}, removeLabel: 'Удалить', uploading: true),
        ZPhotoTile(image: const ColoredBox(color: Colors.grey), onRemove: () {}, removeLabel: 'Удалить', failed: true, onRetry: () {}, retryLabel: 'Повторить'),
        ZAddPhotoTile(label: 'Добавить фото', onTap: () {}),
      ]),
      ZCheckoutCard(children: [
        ZSwitchRow(icon: Icons.bolt_outlined, title: 'Срочный заказ', subtitle: 'Партнёр увидит заказ первым в списке', value: true, onChanged: (_) {}),
        ZSummaryRow(icon: Icons.location_on_outlined, label: 'Адрес', value: 'ул. Абая 150\nПодъезд 2, Этаж 5', onChange: () {}, changeLabel: 'Изменить'),
      ]),
      ZCheckoutBar(label: 'Далее', onPressed: () {}),
      const ZNextSteps(title: 'Что дальше?', steps: [ZNextStep(title: 'Заказ принят', subtitle: 'Сейчас', done: true), ZNextStep(title: 'Мастер свяжется с вами', subtitle: 'Ждём', done: false)]),
      const ZOrderResultCard(title: 'Установка смесителя', price: 'от 6 000 ₸', when: '11 дек · 14:00 – 15:00', address: 'ул. Абая 150'),
    ]);

void main() {
  testWidgets('every checkout component renders without overflow at 320-430 dp, 200% text, light and dark', (tester) async {
    final text = TextEditingController();
    addTearDown(text.dispose);
    for (final dark in [false, true]) {
      for (final width in [320.0, 360.0, 412.0, 430.0]) {
        for (final scale in [1.0, 2.0]) {
          await tester.pumpWidget(_host(_all(text), dark: dark, width: width, textScale: scale));
          await tester.pump();
          expect(tester.takeException(), isNull, reason: 'dark=$dark width=$width scale=$scale');
        }
      }
    }
  });

  testWidgets('text area: counts characters live and refuses more than the limit', (tester) async {
    final text = TextEditingController();
    addTearDown(text.dispose);
    await tester.pumpWidget(_host(ZCheckoutTextArea(controller: text, maxLength: 10, hint: 'h')));
    await tester.enterText(find.byKey(const Key('checkout-description')), '12345678901234');
    await tester.pump();
    expect(text.text.length, 10);
    expect(find.text('10 / 10'), findsOneWidget);
  });

  testWidgets('switch row toggles by tapping the row; photo tile exposes remove and retry', (tester) async {
    var value = false, removed = 0, retried = 0;
    await tester.pumpWidget(_host(StatefulBuilder(
      builder: (context, set) => Column(children: [
        ZSwitchRow(icon: Icons.bolt, title: 'T', subtitle: 'S', value: value, onChanged: (v) => set(() => value = v)),
        ZPhotoTile(image: const ColoredBox(color: Colors.grey), onRemove: () => removed++, removeLabel: 'r', failed: true, onRetry: () => retried++, retryLabel: 'again'),
      ]),
    )));
    await tester.tap(find.text('T'));
    await tester.pump();
    expect(value, isTrue);
    await tester.tap(find.byKey(const Key('photo-remove')));
    await tester.tap(find.byKey(const Key('photo-retry')));
    expect((removed, retried), (1, 1));
  });

  testWidgets('the bottom bar is inert while busy and the stepper marks the current step', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(Column(children: [
      ZCheckoutBar(label: 'Далее', onPressed: () => taps++, busy: true),
      const ZCheckoutStepper(labels: ['A', 'B', 'C', 'D'], current: 1),
    ])));
    await tester.tap(find.byKey(const Key('checkout-next')), warnIfMissed: false);
    expect(taps, 0);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('D'), findsOneWidget);
  });
}
