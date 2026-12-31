import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/showcase.dart';
import 'package:zangar_design/zangar_design.dart';

import 'catalog/catalog.dart';

/// The readiness matrix on the shared widgets: every app theme, language, theme mode, reference viewport and text size
/// must lay out without overflow. Real devices (TalkBack, VoiceOver, keyboards) are not covered by this.
/// Flutter's contrast guideline guesses the two colours from a histogram of the pixels, and for the 13 px badge and
/// field-error labels it picks the anti-aliased border instead of the text (it reports 1.3-1.6 where the tokens give
/// 5.5-8.8). Only those labels are skipped here; their colour pairs are computed exactly in the test below.
class _Contrast extends MinimumTextContrastGuideline {
  const _Contrast(this.skip);
  final Set<String> skip;
  @override
  bool shouldSkipNode(SemanticsData data) => skip.contains(data.label) || super.shouldSkipNode(data);
}

const _smallLabels = {
  'Ожидает подтверждения', 'Подтверждена', 'Выполнен', 'Отменён', 'Отклонён', 'Спор открыт', 'Заполните поле',
  'Растауды күтуде', 'Расталды', 'Орындалды', 'Бас тартылды', 'Қабылданбады', 'Дау ашылды', 'Өрісті толтырыңыз',
  'Awaiting confirmation', 'Confirmed', 'Completed', 'Cancelled', 'Declined', 'Dispute open', 'Fill in this field',
};

double _ratio(Color a, Color b) {
  final (la, lb) = (a.computeLuminance(), b.computeLuminance());
  return la > lb ? (la + 0.05) / (lb + 0.05) : (lb + 0.05) / (la + 0.05);
}

void main() {
  setUpAll(loadCatalogFonts);

  Widget gallery(ShowcaseApp app, String language, bool dark, double scale) => MaterialApp(
    theme: showcaseTheme(app, dark: dark),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: true),
      child: child!,
    ),
    home: Scaffold(body: ShowcaseGallery(language: language)),
  );

  for (final app in ShowcaseApp.values) {
    for (final language in showcaseLanguages) {
      for (final dark in [false, true]) {
        testWidgets('${app.name} $language ${dark ? 'dark' : 'light'}: no overflow at any viewport and text size', (
          tester,
        ) async {
          for (final size in showcaseViewports.values.nonNulls) {
            for (final scale in showcaseTextScales) {
              sizeView(tester, size);
              await tester.pumpWidget(gallery(app, language, dark, scale));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull, reason: '$size at $scale');
            }
          }
        });

        testWidgets('${app.name} $language ${dark ? 'dark' : 'light'}: tap targets, labels and contrast', (tester) async {
          final semantics = tester.ensureSemantics();
          sizeView(tester, const Size(412, 2600));
          await tester.pumpWidget(gallery(app, language, dark, 1));
          await tester.pumpAndSettle();
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(const _Contrast(_smallLabels)));
          semantics.dispose();
        });
      }
    }
  }

  test('badge and field-error colours reach WCAG AA in every app theme', () {
    for (final app in ShowcaseApp.values) {
      for (final dark in [false, true]) {
        final theme = showcaseTheme(app, dark: dark);
        final z = theme.extension<ZangarColors>()!;
        for (final pair in [z.pending, z.confirmed, z.success, z.neutral]) {
          expect(_ratio(pair.fg, pair.bg), greaterThanOrEqualTo(4.5), reason: '${app.name} dark=$dark');
        }
        for (final background in [theme.scaffoldBackgroundColor, z.card]) {
          expect(_ratio(z.danger, background), greaterThanOrEqualTo(4.5), reason: '${app.name} dark=$dark error');
        }
      }
    }
  });

  testWidgets('the shell switches viewport and language', (tester) async {
    sizeView(tester, const Size(1200, 900));
    await tester.pumpWidget(const ZShowcase());
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('window'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('320×568').last);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(ShowcaseGallery)), const Size(320, 568));
  });

  test('window classes follow the breakpoint tokens', () {
    expect(ZWindowClass.of(599), ZWindowClass.compact);
    expect(ZWindowClass.of(600), ZWindowClass.medium);
    expect(ZWindowClass.of(840), ZWindowClass.expanded);
    expect(ZWindowClass.of(1200), ZWindowClass.large);
    expect(ZWindowClass.of(1920), ZWindowClass.extraLarge);
    expect(ZWindowClass.large >= ZWindowClass.medium, isTrue);
  });

  testWidgets('reduced motion: no spinner and no duration', (tester) async {
    late Duration duration;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) {
              duration = ZReducedMotion.duration(context);
              return const ZLoadingState(label: 'Loading');
            },
          ),
        ),
      ),
    );
    expect(duration, Duration.zero);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('shimmer pulses, and stands still with reduced motion', (tester) async {
    Widget app({required bool reduced}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: const ZShimmer(child: ZSkeleton(width: 100)),
      ),
    );
    await tester.pumpWidget(app(reduced: false));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(app(reduced: true));
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });
}
