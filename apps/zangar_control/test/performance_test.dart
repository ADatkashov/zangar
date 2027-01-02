import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/partners/partners_api.dart';
import 'package:zangar_control/partners/performance.dart';
import 'package:zangar_control/ui/company_card_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'onboarding_test.dart' show FakePartners;
import 'partners_api_test.dart' show api, json;

class PerformanceFixture extends FakePartners implements PerformanceApi {
  PerformanceFixture() {
    partnerItems = [const Partner(id: 'p1', name: 'Мастер ТОО', city: 'Алматы')];
  }
  Object? error;
  final reportCalls = <String>[];
  @override
  Future<PerformanceReport> performance({required String id, required bool specialist}) async {
    reportCalls.add('$id:$specialist');
    if (error != null) throw error!;
    return PerformanceReport(
      orders30: 2,
      completed30: 1,
      cancelled30: 0,
      punctual: 5,
      quality: 4,
      tidy: 3,
      orders: 12,
      completed: 9,
      reviews: 6,
      rating: 4.5,
      stars: const [0, 0, 1, 1, 4],
      months: [
        for (int i = 1; i <= 6; i++)
          (
            month: '2026-0$i',
            completed: i.isOdd ? 2 : 1,
            reviews: 1,
            rating: const [4.0, 5.0, 3.0, 5.0, 5.0, 5.0][i - 1],
          ),
      ],
    );
  }
}

void main() {
  test('report sends exactly one scope and preserves an unrated month', () async {
    for (final specialist in [true, false]) {
      final report = await api((r) async {
        expect(r.url.path, '/api/v1/control/performance');
        expect(r.url.queryParameters, {if (specialist) 'specialistId': 's' else 'partnerId': 'p'});
        return json({
          'orders30': 0,
          'completed30': 0,
          'cancelled30': 0,
          'punctual': 0,
          'quality': 0,
          'tidy': 0,
          'orders': 0,
          'completed': 0,
          'reviews': 0,
          'stars': [0, 0, 0, 0, 0],
          'months': [
            for (int i = 1; i <= 6; i++) {'month': '2026-0$i', 'completed': 0, 'reviews': 0},
          ],
        });
      }).performance(id: specialist ? 's' : 'p', specialist: specialist);
      expect(report.rating, isNull);
      expect(report.months.last.rating, isNull);
    }
  });
  testWidgets('a team row on the company card opens the profile', (t) async {
    await t.binding.setSurfaceSize(const Size(1224, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final fixture = PerformanceFixture()..specialistItems = [const Specialist(id: 'sp1', name: 'Айдос', linked: true)];
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: CompanyCardScreen(partner: fixture.partnerItems.single, partners: fixture),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('team-sp1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('company-card')), findsNothing);
    expect(t.takeException(), isNull);
  });
}
