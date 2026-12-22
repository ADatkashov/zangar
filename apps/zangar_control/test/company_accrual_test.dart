import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/ui/finance_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'company_history_test.dart' show CompanyOrdersFixture;

void main() {
  test('rejects unrelated partner on an older unfiltered server', () async {
    final api = HttpControlOrdersApi(
      baseUrl: 'https://hs.test',
      send: (build) async {
        expect(build().url.queryParameters, {'partnerId': 'p1'});
        return http.Response(
          '[{"partnerId":"p2","partnerName":"P","payableTenge":1,"clawbackTenge":0,"netTenge":1,"legs":1}]',
          200,
        );
      },
    );
    await expectLater(api.accrual('p1'), throwsFormatException);
  });
  for (final lang in ['en', 'ru', 'kk']) {
    testWidgets('accrual retries only selected company $lang', (t) async {
      final api = CompanyOrdersFixture()..failure = 403;
      await t.binding.setSurfaceSize(const Size(320, 720));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        MaterialApp(
          theme: lang == 'ru' ? zangarLightTheme() : zangarDarkTheme(),
          locale: Locale(lang),
          supportedLocales: const [Locale('en'), Locale('ru'), Locale('kk')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showPartnerAccrual(context, api, 'p1'),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();
      expect(api.calls, ['accrual:p1']);
      expect(find.byKey(const Key('fin-legs-error')), findsOneWidget);
      api.failure = null;
      final retry = find
          .descendant(
            of: find
                .ancestor(
                  of: find.byKey(const Key('fin-legs-error')),
                  matching: find.byType(Column),
                )
                .first,
            matching: find.byType(TextButton),
          )
          .first;
      await t.ensureVisible(retry);
      await t.pumpAndSettle();
      await t.tap(retry);
      await t.pumpAndSettle();
      expect(api.calls, ['accrual:p1', 'accrual:p1', 'payoutLegs:p1']);
      expect(find.text('11\u00a0400\u00a0₸'), findsNWidgets(4));
      expect(t.takeException(), isNull);
    });
  }
}
