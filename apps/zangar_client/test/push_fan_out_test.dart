import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_client/beauty/push_fan_out.dart';
import 'package:zangar_push/zangar_push.dart';

void main() {
  testWidgets('a failed Beauty registration is retried until it succeeds; a revoke ends the retries', (t) async {
    var failures = 2;
    final secondaryCalls = <String>[];
    final api = FanOutPushApi(
      baseUrl: 'http://home.test',
      send: (build) async => http.Response('', 204),
      secondary: PushApi(
        baseUrl: 'http://beauty.test',
        send: (build) async {
          secondaryCalls.add(build().method);
          return http.Response('', failures-- > 0 ? 503 : 204);
        },
      ),
      retryDelays: const [Duration(seconds: 30), Duration(minutes: 2)],
    );
    Future<void> register() => api.register(app: PushApp.client, installationId: 'i', token: 'k', locale: 'ru');

    await register();
    expect(secondaryCalls, ['PUT']);
    await t.pump(const Duration(seconds: 30));
    await t.pump(const Duration(minutes: 2));
    expect(secondaryCalls, ['PUT', 'PUT', 'PUT']);
    await t.pump(const Duration(hours: 2));
    expect(secondaryCalls.length, 3, reason: 'it succeeded');

    failures = 99;
    await register();
    await api.revoke(app: PushApp.client, installationId: 'i');
    final after = secondaryCalls.length;
    await t.pump(const Duration(hours: 2));
    expect(secondaryCalls.length, after);
  });
}
