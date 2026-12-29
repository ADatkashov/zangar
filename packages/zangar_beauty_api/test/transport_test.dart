import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

void main() {
  test('repeats list query values and reports the server error code', () async {
    late Uri seen;
    final api = BeautyTransport(
      baseUrl: 'https://beauty.test',
      send: (build) async {
        seen = build().url;
        return http.Response('{"code":"stale_version"}', 409);
      },
    );
    await expectLater(
      api.call('GET', '/x', query: {'serviceIds': ['a', 'b'], 'skip': null}),
      throwsA(isA<BeautyException>().having((e) => e.code, 'code', 'stale_version')),
    );
    expect(seen.toString(), 'https://beauty.test/api/v1/x?serviceIds=a&serviceIds=b');
  });

  test('a request that never gets an answer is offline', () async {
    final api = BeautyTransport(baseUrl: 'https://beauty.test', send: (_) async => throw http.ClientException('down'));
    await expectLater(api.call('GET', '/x'), throwsA(isA<BeautyException>().having((e) => e.offline, 'offline', true)));
  });
}
