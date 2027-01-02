import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/orders/orders_api.dart';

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
}
