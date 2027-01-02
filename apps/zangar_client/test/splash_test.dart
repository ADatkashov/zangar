import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/shell/splash_screen.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  Future<void> pumpSplash(
    WidgetTester t, {
    String lang = 'ru',
    Size size = const Size(400, 800),
    double textScale = 1,
    bool reduceMotion = false,
  }) async {
    t.view.physicalSize = size * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MediaQuery(
        data: MediaQueryData(size: size, textScaler: TextScaler.linear(textScale), disableAnimations: reduceMotion),
        child: MaterialApp(
          theme: zangarLightTheme(bundledFonts: true),
          locale: Locale(lang),
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const SplashScreen(),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 100));
  }

  testWidgets('shows mark, wordmark, localized tagline and the loading dots in RU, KK and EN', (t) async {
    for (final (lang, tagline, loading) in [
      ('ru', 'Сервисы для\nвашей повседневной жизни', 'Загрузка приложения'),
      ('kk', 'Күнделікті өміріңізге арналған қызметтер', 'Қолданба жүктелуде'),
      ('en', 'Services for\nyour everyday life', 'Loading the app'),
    ]) {
      await pumpSplash(t, lang: lang);
      expect(find.byKey(const Key('splash')), findsOneWidget, reason: lang);
      expect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is ZangarMarkPainter), findsOneWidget, reason: lang);
      expect(find.text('ZANGAR'), findsOneWidget, reason: lang);
      expect(find.text(tagline), findsOneWidget, reason: lang);
      expect(find.bySemanticsLabel(loading), findsOneWidget, reason: lang);
      expect(t.takeException(), isNull, reason: lang);
    }
  });

  testWidgets('the splash is not interactive and offers no navigation', (t) async {
    await pumpSplash(t);
    expect(find.byType(ElevatedButton), findsNothing);
    expect(find.byType(TextButton), findsNothing);
    expect(find.byType(InkWell), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('small screen with 200% text scales without overflow', (t) async {
    await pumpSplash(t, size: const Size(320, 568), textScale: 2);
    expect(t.takeException(), isNull);
    // The block scrolls on screens that are too short instead of clipping the tagline.
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(find.text('Сервисы для\nвашей повседневной жизни'), findsOneWidget);
  });

  testWidgets('loading dots animate, and stay still when the system asks for reduced motion', (t) async {
    List<Color?> dotColors() => [
          for (final e in t.widgetList<Container>(find.descendant(of: find.byType(ZangarLoadingDots), matching: find.byType(Container))))
            (e.decoration as BoxDecoration).color,
        ];

    await pumpSplash(t);
    final first = dotColors();
    expect(first, hasLength(3));
    await t.pump(const Duration(milliseconds: 400));
    expect(dotColors(), isNot(first), reason: 'the lit dot travels while loading');

    await pumpSplash(t, reduceMotion: true);
    final still = dotColors();
    await t.pump(const Duration(milliseconds: 400));
    expect(dotColors(), still);
    expect(still[1], const Color(0xFFE6D9FF), reason: 'the middle dot is lit, as in the reference');
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('semantics: the mark and the loading state are announced, decorative dots are hidden', (t) async {
    final handle = t.ensureSemantics();
    await pumpSplash(t);
    expect(find.bySemanticsLabel('ZANGAR'), findsWidgets);
    expect(find.bySemanticsLabel('Загрузка приложения'), findsOneWidget);
    expect(t.getSemantics(find.bySemanticsLabel('Загрузка приложения')).flagsCollection.isButton, isFalse);
    handle.dispose();
  });
}
