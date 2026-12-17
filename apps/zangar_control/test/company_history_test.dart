import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/partners/partners_api.dart';
import 'package:zangar_control/ui/specialist_history.dart';
import 'package:zangar_design/zangar_design.dart';

import 'orders_test.dart' show FakeOrders;

class CompanyOrdersFixture extends FakeOrders implements OrderHistoryApi, PartnerAccrualApi {
  @override
  Future<ControlPayout?> accrual(String id) async {
    calls.add('accrual:$id');
    if (failure != null) throw ControlApiException(failure!, 'error');
    return payoutItems.where((p) => p.partnerId == id).firstOrNull;
  }
  int? failure;
  @override
  Future<({List<ControlOrder> items, bool more})> history({
    required String ownerId,
    required bool company,
    required bool completed,
    required String query,
    required int offset,
    required int limit,
  }) async {
    calls.add('$ownerId:$company:$completed:$query:$offset:$limit');
    if (failure != null) throw ControlApiException(failure!, 'error');
    return (
      items: [
        if (offset == 0) FakeOrders.order,
        if (!completed) FakeOrders.orderWithPoint,
      ],
      more: offset == 0,
    );
  }
}

void main() {
  test('scope cannot be changed through history search', () async {
    final api = HttpControlOrdersApi(
      baseUrl: 'https://hs.test',
      send: (build) async {
        final uri = build().url;
        expect(uri.path, '/api/v1/control/order-history');
        expect(uri.queryParameters, {
          'partnerId': 'p1',
          'status': 'completed',
          'q': 'Үй %&specialistId=x',
          'offset': '8',
          'limit': '8',
        });
        return http.Response('{"items":[],"more":false}', 200);
      },
    );
    expect(
      (await api.history(
        ownerId: 'p1',
        company: true,
        completed: true,
        query: 'Үй %&specialistId=x',
        offset: 8,
        limit: 8,
      )).more,
      isFalse,
    );
  });
  for (final lang in ['en', 'kk', 'ru']) {
    testWidgets('company paging and search $lang', (t) async {
      final api = CompanyOrdersFixture();
      final width = lang == 'ru' ? 1200.0 : 320.0;
      await t.binding.setSurfaceSize(Size(width, 1600));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        MaterialApp(
          theme: lang == 'kk' ? zangarDarkTheme() : zangarLightTheme(),
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          locale: Locale(lang),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 1600),
              textScaler: TextScaler.linear(width == 320 ? 2 : 1),
            ),
            child: SpecialistHistory.company(
              company: const Partner(
                id: 'p1',
                name: 'Мастер ТОО',
                city: 'Алматы',
              ),
              api: api,
              onBack: () {},
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(api.calls.single, 'p1:true:false::0:8');
      Future<void> tap(String key) async {
        final finder = find.byKey(Key(key));
        await t.ensureVisible(finder);
        await t.tap(finder);
        await t.pumpAndSettle();
      }

      await tap('history-next');
      expect(api.calls.last, 'p1:true:false::8:8');
      await t.enterText(find.byKey(const Key('history-search')), ' Үй ');
      await t.pump(const Duration(milliseconds: 350));
      await t.pumpAndSettle();
      expect(api.calls.last, 'p1:true:false:Үй:0:8');
      api.failure = lang == 'kk' ? 404 : 403;
      await tap('history-completed-true');
      expect(api.calls.last, 'p1:true:true:Үй:0:8');
      expect(find.textContaining('Электрик'), findsNothing);
      expect(t.takeException(), isNull);
    });
  }
}
