import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_pro/jobs/jobs_api.dart';
import 'package:zangar_pro/jobs/models.dart';

void main() {
  for (final status in [401, 403]) {
    test(
      'support, disputes and job photos propagate HTTP $status and request ID',
      () async {
        final api = HttpJobsApi(
          baseUrl: 'https://hs.test',
          send: (build) async {
            expect(build().headers['Accept'], 'application/json');
            return http.Response(
              '{"code":"denied","correlationId":"trace"}',
              status,
            );
          },
        );
        final denied = throwsA(
          isA<JobsApiException>()
              .having((e) => e.status, 'status', status)
              .having((e) => e.code, 'code', 'denied')
              .having((e) => e.correlationId, 'correlation ID', 'trace'),
        );
        await expectLater(api.disputes(), denied);
        await expectLater(api.disputeMessages('d'), denied);
        await expectLater(api.postDisputeMessage('d', 'm', 'body'), denied);
        await expectLater(api.supportRequests(), denied);
        await expectLater(
          api.createSupport('s', category: 'other', message: 'body'),
          denied,
        );
        await expectLater(api.supportMessages('s'), denied);
        await expectLater(api.postSupportMessage('s', 'm', 'body'), denied);
        await expectLater(
          api.problemReport('j', reasonCode: 'other', comment: 'body'),
          denied,
        );
        await expectLater(
          api.rescheduleRequest(
            'j',
            requestedSlotIso: '2026-12-08T10:00:00+05:00',
          ),
          denied,
        );
        await expectLater(api.photos('j'), denied);
        await expectLater(
          api.reservePhoto(
            'j',
            kind: PhotoKind.before,
            contentType: 'image/jpeg',
            sizeBytes: 42,
          ),
          denied,
        );
        await expectLater(api.confirmPhoto('j', 'p'), denied);
        await expectLater(api.photoViewUrl('j', 'p'), denied);
      },
    );
  }

  test('both thread routes rebuild requests on refresh without changing message IDs', () async {
    final seen = <String>[];
    const msg = {
      'id': 'm',
      'authorRole': 'STAFF',
      'body': 'Жауап',
      'createdAt': '2026-12-08T05:00:00Z',
    };
    final api = HttpJobsApi(
      baseUrl: 'https://hs.test',
      send: (build) async {
        final first = build() as http.Request;
        final retry = build() as http.Request;
        expect(identical(first, retry), isFalse);
        expect(retry.url, first.url);
        expect(retry.bodyBytes, first.bodyBytes);
        seen.add('${retry.method} ${retry.url.path}');
        if (retry.method == 'POST') {
          expect(jsonDecode(retry.body), {'id': 'm', 'body': 'Жауап'});
        }
        return http.Response.bytes(
          utf8.encode(jsonEncode(retry.method == 'GET' ? [msg] : msg)),
          200,
        );
      },
    );
    expect((await api.disputeMessages('d')).single.body, 'Жауап');
    expect((await api.postDisputeMessage('d', 'm', 'Жауап')).id, 'm');
    expect((await api.supportMessages('s')).single.body, 'Жауап');
    expect((await api.postSupportMessage('s', 'm', 'Жауап')).id, 'm');
    expect(seen, [
      for (final route in ['disputes/d', 'support-requests/s'])
        for (final method in ['GET', 'POST'])
          '$method /api/v1/pro/$route/messages',
    ]);
  });

  test(
    'support creation accepts both first write and replay with the same URL',
    () async {
      var calls = 0;
      final api = HttpJobsApi(
        baseUrl: 'https://hs.test',
        send: (build) async {
          final request = build() as http.Request;
          expect(request.method, 'PUT');
          expect(request.url.path, '/api/v1/pro/support-requests/s');
          expect(jsonDecode(request.body), {
            'category': 'other',
            'message': 'Help',
          });
          return http.Response(
            jsonEncode({
              'id': 's',
              'category': 'other',
              'message': 'Help',
              'status': 'open',
              'createdAt': '2026-12-08T05:00:00Z',
            }),
            calls++ == 0 ? 201 : 200,
          );
        },
      );
      for (var i = 0; i < 2; i++) {
        final result = await api.createSupport(
          's',
          category: 'other',
          message: 'Help',
        );
        expect(result.id, 's');
      }
      expect(calls, 2);
    },
  );
}
