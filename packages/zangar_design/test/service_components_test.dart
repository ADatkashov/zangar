import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

Widget _host(Widget child, {bool dark = false, double textScale = 1, double width = 390}) => MaterialApp(
      theme: zangarLightTheme(),
      darkTheme: zangarDarkTheme(),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: MediaQuery(
        data: MediaQueryData(size: Size(width, 800), textScaler: TextScaler.linear(textScale)),
        child: Scaffold(body: SizedBox(width: width, child: SingleChildScrollView(child: child))),
      ),
    );

Widget _gallery(int n) => ZServiceGallery(count: n, imageBuilder: (_, i) => ColoredBox(key: Key('img-$i'), color: Colors.grey));

void main() {
  testWidgets('gallery: the counter follows the swipe, and is hidden for one photo; no photos draw a placeholder', (tester) async {
    await tester.pumpWidget(_host(_gallery(6)));
    expect(find.text('1/6'), findsOneWidget);
    await tester.fling(find.byKey(const Key('gallery-pages')), const Offset(-400, 0), 1500);
    await tester.pumpAndSettle();
    expect(find.text('2/6'), findsOneWidget);

    await tester.pumpWidget(_host(_gallery(1)));
    expect(find.byKey(const Key('gallery-counter')), findsNothing);
    expect(find.byKey(const Key('img-0')), findsOneWidget);

    await tester.pumpWidget(_host(_gallery(0)));
    expect(find.byKey(const Key('gallery-empty')), findsOneWidget);
  });

  testWidgets('every component renders without overflow at all widths, 200% text, light and dark', (tester) async {
    for (final dark in [false, true]) {
      for (final width in [320.0, 360.0, 390.0, 412.0, 430.0]) {
        for (final scale in [1.0, 2.0]) {
          await tester.pumpWidget(_host(
            dark: dark,
            width: width,
            textScale: scale,
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                ZServiceDetailsHeader(title: 'Детали услуги', favorite: true, onBack: () {}, onFavorite: () {}, onShare: () {}),
                _gallery(3),
                const ZServiceInfoCard(title: 'Установка смесителя', description: 'Установка, замена и подключение смесителей', price: 'от 6 000 ₸', rating: ZServiceRating(rating: '4,9', reviews: '328 отзывов')),
                const ZBenefitsRow(items: [
                  ZBenefit(Icons.verified_user_outlined, 'Гарантия до 12 мес'),
                  ZBenefit(Icons.schedule_rounded, 'В удобное время'),
                  ZBenefit(Icons.credit_card_outlined, 'Прозрачная цена'),
                ]),
                const ZIncludedCard(title: 'Что входит', items: ['Демонтаж старого смесителя', 'Установка и подключение нового', 'Проверка на протечки', 'Уборка рабочего места']),
                ZMasterCard(name: 'Алмат С.', photo: null, verified: true, specialty: 'Сантехник', experience: '5 лет опыта', rating: const ZServiceRating(rating: '4,9', reviews: '328 отзывов', size: 24), onTap: () {}),
              ]),
            ),
          ));
          expect(tester.takeException(), isNull, reason: 'dark=$dark width=$width scale=$scale');
        }
      }
    }
  });

  testWidgets('order bar: enabled button fires, disabled does not', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(ZServiceOrderBar(label: 'Заказать услугу', onPressed: () => taps++)));
    await tester.tap(find.byKey(const Key('order-button')));
    expect(taps, 1);
    await tester.pumpWidget(_host(const ZServiceOrderBar(label: 'Заказать услугу', onPressed: null)));
    await tester.tap(find.byKey(const Key('order-button')), warnIfMissed: false);
    expect(taps, 1);
  });

  testWidgets('master card without a photo shows the initial, without a verification no badge, not tappable without onTap', (tester) async {
    await tester.pumpWidget(_host(const ZMasterCard(name: 'Алмат С.', photo: null, verified: false, rating: ZServiceRating(rating: null, reviews: 'Пока нет отзывов'))));
    expect(find.text('А'), findsOneWidget);
    expect(find.byKey(const Key('master-verified')), findsNothing);
    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
  });
}
