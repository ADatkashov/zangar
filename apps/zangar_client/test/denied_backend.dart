import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_client/booking/http_backend.dart';

(HttpBackend, Matcher) deniedBackend(int status) {
  final api = HttpBackend(
    baseUrl: 'https://x.test',
    send: (build) async {
      expect(build().headers['Accept'], 'application/json');
      return http.Response('{"code":"denied","correlationId":"test-id"}', status);
    },
  );
  final denied = throwsA(
    isA<BookingApiException>()
        .having((e) => e.status, 'status', status)
        .having((e) => e.code, 'code', 'denied')
        .having((e) => e.correlationId, 'correlationId', 'test-id'),
  );
  return (api, denied);
}
