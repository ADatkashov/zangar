import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_client/booking/http_backend.dart';

void main() {
  for (final status in [401, 403, 404]) {
    test('order payment propagates HTTP $status for inaccessible orders', () async {
      final api = HttpBackend(
        baseUrl: 'https://example.test',
        send: (build) async {
          expect(build().url.path, '/api/v1/me/orders/o1/payment');
          return http.Response('{"code":"order_not_found"}', status);
        },
      );
      await expectLater(api.orderPayment('o1'), throwsA(isA<BookingApiException>().having((e) => e.status, 'status', status)));
    });
  }

  test('only a missing payment is treated as an empty order payment', () async {
    final api = HttpBackend(
      baseUrl: 'https://example.test',
      send: (_) async => http.Response('{"code":"payment_not_found"}', 404),
    );
    expect(await api.orderPayment('o1'), isNull);
  });

  test('rebuilding a payment request preserves the idempotency key', () async {
    final api = HttpBackend(
      baseUrl: 'https://example.test',
      send: (build) async {
        final first = build();
        final retry = build();
        expect(retry, isNot(same(first)));
        for (final request in [first, retry]) {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/v1/me/orders/o1/payment-intents');
          expect(request.headers['Idempotency-Key'], 'stable-key');
        }
        return http.Response('{"code":"forbidden"}', 403);
      },
    );
    await expectLater(api.createIntent('o1', 'stable-key'), throwsA(isA<BookingApiException>()));
  });
}
