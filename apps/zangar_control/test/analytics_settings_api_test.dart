import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_control/analytics/analytics_reports_api.dart';
import 'package:zangar_control/settings/platform_settings_api.dart';

http.Response _ok(Object body, {Map<String, String>? headers}) => http.Response(
  jsonEncode(body),
  200,
  headers: {'content-type': 'application/json; charset=utf-8', ...?headers},
);

void main() {
  final from = DateTime.utc(2026, 12, 1);
  final to = DateTime.utc(2026, 12, 8);

  test('report query carries only set filters and repeats status', () async {
    final log = <http.Request>[];
    final api = HttpAnalyticsReportsApi(
      baseUrl: 'https://hs.test',
      send: (build) async {
        log.add(build() as http.Request);
        return _ok({'metrics': []});
      },
    );
    await api.preview(
      ReportParams(
        type: 'orders',
        from: from,
        to: to,
        city: ' Almaty ',
        statuses: const ['completed', 'cancelled'],
        paidOnly: true,
      ),
    );
    final u = log.single.url;
    expect(u.path, '/api/v1/control/analytics/reports/preview');
    expect(u.queryParametersAll['status'], ['completed', 'cancelled']);
    expect(u.queryParameters['city'], 'Almaty');
    expect(u.queryParameters['paidOnly'], 'true');
    expect(u.queryParameters.containsKey('group'), isFalse);
  });

  test('export returns bytes and the truncated flag', () async {
    final api = HttpAnalyticsReportsApi(
      baseUrl: 'https://hs.test',
      send: (build) async => http.Response(
        'a,b\n1,2\n',
        200,
        headers: {'x-report-truncated': 'true'},
      ),
    );
    final r = await api.exportCsv(
      ReportParams(type: 'finance', from: from, to: to),
    );
    expect(utf8.decode(r.bytes), startsWith('a,b'));
    expect(r.truncated, isTrue);
  });

  test('maintenance mode and window use the documented bodies', () async {
    final log = <http.Request>[];
    final api = HttpPlatformSettingsApi(
      baseUrl: 'https://hs.test',
      send: (build) async {
        log.add(build() as http.Request);
        return _ok({'inForce': true});
      },
    );
    await api.setMaintenanceMode(enabled: true, message: ' Back soon ');
    await api.scheduleWindow(
      startsAt: from,
      endsAt: to,
      reason: 'planned_update',
    );
    await api.clearWindow();
    expect(log[0].method, 'PUT');
    expect(jsonDecode(log[0].body), {'enabled': true, 'message': 'Back soon'});
    expect(log[1].url.path, '/api/v1/control/settings/maintenance/window');
    expect(jsonDecode(log[1].body)['reason'], 'planned_update');
    expect(log[2].method, 'DELETE');
  });
}
