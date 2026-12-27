import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_observability/zangar_observability.dart';

void main() {
  test('correlation and source frames use bounded formats', () {
    expect(correlationId(), matches(RegExp(r'^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$')));
    final trace = safeStack(StackTrace.fromString(
      '#0 secret (package:zangar_client/main.dart:12:3)\n#1 secret (https://invalid/secret)',
    )).toString();
    expect(trace, contains('main.dart:12:3'));
    expect(trace, isNot(contains('secret')));
  });

  test('exception text and payload cannot enter classification', () {
    expect(failureCode(const FormatException('OTP', 'sensitive')), 'format');
    expect(failureCode('Bearer token'), 'unexpected');
  });

  test('default consent leaves request unchanged and never retries', () async {
    final diagnostics = Diagnostics(Application.control);
    var calls = 0;
    final send = diagnostics.instrument((build) async {
      calls++;
      expect(build().headers, isEmpty);
      return http.Response('', 503);
    });
    final result = await send(() => http.Request('POST', Uri.parse('https://example.invalid')));
    expect(result.statusCode, 503);
    expect(calls, 1);
  });
}
