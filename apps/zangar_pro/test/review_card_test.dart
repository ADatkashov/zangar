import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/app.dart' show proDarkTheme, proLightTheme;
import 'package:zangar_pro/ui/review_card.dart';
import 'package:zangar_pro/ui/strings.dart';

/// The unpublished badge must stay on one line in the narrowest card (320 dp, 2.0x text), in every locale.
void main() {
  for (final lang in ['ru', 'kk', 'en']) {
    for (final dark in [false, true]) {
      testWidgets('unpublished review badge is single-line without overflow: $lang${dark ? ' dark' : ''} 320dp x2.0', (t) async {
        t.view.devicePixelRatio = 2;
        t.view.physicalSize = const Size(320, 800) * 2;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          MaterialApp(
            locale: Locale(lang),
            supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: dark ? proDarkTheme() : proLightTheme(),
            builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(2)), child: w!),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Builder(
                  builder: (c) => ReviewCard(
                    review: ProReview(
                      id: 'u1',
                      bookingId: 'b1',
                      orderNumber: 'Z-100138',
                      serviceTitle: 'Установка розетки',
                      rating: 4,
                      comment: 'Качественно установил розетку.',
                      published: false,
                      createdAt: DateTime(2026, 12, 8, 12),
                    ),
                    onTap: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'no overflow');
        final label = Strings(lang)['notPublished'];
        final text = find.text(label);
        expect(text, findsOneWidget);
        // Frame 127:203922: the row carries no order number.
        expect(find.textContaining('Z-100138'), findsNothing);
        // One 13 sp line at 2.0x is ~26-42 dp; a wrapped label would be at least twice that.
        expect(t.getSize(text).height, lessThan(13 * 2 * 1.7), reason: 'badge label wrapped to two lines');
      });
    }
  }
}
