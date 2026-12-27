import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/shell/splash.dart';

Future<void> _pump(
  WidgetTester t, {
  required Size size,
  required double textScale,
  required ThemeMode mode,
}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: proLightTheme(),
      darkTheme: proDarkTheme(),
      themeMode: mode,
      builder: (c, w) => MediaQuery(
        data: MediaQuery.of(c)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: w!,
      ),
      home: const SplashScreen(),
    ),
  );
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final size in const [Size(320, 568), Size(400, 800), Size(800, 600)]) {
      testWidgets('splash lays out without overflow: $size $mode, 200 % text', (
        t,
      ) async {
        await _pump(t, size: size, textScale: 2, mode: mode);
        expect(t.takeException(), isNull);
        expect(find.byKey(const Key('splash')), findsOneWidget);
        expect(find.text('ZANGAR'), findsOneWidget);
        expect(find.text('PRO'), findsOneWidget);
      });
    }
  }

  testWidgets(
    'splash exposes the brand to screen readers and shows a progress indicator',
    (t) async {
      await _pump(
        t,
        size: const Size(400, 800),
        textScale: 1,
        mode: ThemeMode.light,
      );
      expect(find.bySemanticsLabel('ZANGAR PRO'), findsWidgets);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    },
  );

  testWidgets('wordmark stays readable on the dark ground', (t) async {
    await _pump(
      t,
      size: const Size(400, 800),
      textScale: 1,
      mode: ThemeMode.dark,
    );
    final text = t.widget<Text>(find.text('ZANGAR'));
    final bg = t
        .widget<Scaffold>(find.byKey(const Key('splash')))
        .backgroundColor;
    expect(bg, isNull); // theme ground
    expect(text.style!.color!.computeLuminance(), greaterThan(0.6));
  });

  testWidgets('splash uses the reference cream ground in light theme', (
    t,
  ) async {
    await _pump(
      t,
      size: const Size(400, 800),
      textScale: 1,
      mode: ThemeMode.light,
    );
    final scaffold = t.widget<Scaffold>(find.byKey(const Key('splash')));
    expect(scaffold.backgroundColor, const Color(0xFFFBF6F0));
  });
}
