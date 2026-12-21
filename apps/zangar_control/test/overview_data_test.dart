import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_control/catalog/catalog_api.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/partners/partners_api.dart';
import 'package:zangar_control/shell/overview_data.dart';

import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi;

void main() {
  for (final status in [401, 403]) {
    test(
      'denied dashboard ($status) never loads fallback clients or partners',
      () async {
        const base = 'https://home.invalid';
        final fallbackRequests = <String>[];
        Future<http.Response> fallback(
          http.BaseRequest Function() build,
        ) async {
          fallbackRequests.add(build().url.path);
          return http.Response('[]', 200);
        }

        final data = OverviewData(
          disputesApi: FakeApi([]),
          supportApi: FakeSupport(),
          ordersApi: HttpControlOrdersApi(
            baseUrl: base,
            send: (build) async => build().url.path.endsWith('/dashboard')
                ? http.Response('{"code":"denied"}', status)
                : http.Response('[]', 200),
          ),
          partnersApi: HttpPartnersApi(baseUrl: base, send: fallback),
          catalogApi: HttpCatalogApi(baseUrl: base, send: fallback),
        );

        await expectLater(
          data.summary,
          throwsA(
            isA<ControlApiException>().having(
              (e) => e.status,
              'status',
              status,
            ),
          ),
        );
        expect(await data.clients, isNull);
        expect(await data.partners, isNull);
        expect(fallbackRequests, isEmpty);
      },
    );
  }
}
