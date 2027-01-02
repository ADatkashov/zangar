import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_pro/jobs/jobs_api.dart';
import 'package:zangar_pro/jobs/models.dart';

Map<String, dynamic> job(String status, {int version = 1}) => {
  'id': 'j1',
  'status': status,
  'serviceTitle': 'Электрик',
  'slot': '2026-12-08T10:00:00+05:00',
  'street': 'Абая 10',
  'apartment': '25',
  'note': 'Домофон',
  'version': version,
};

HttpJobsApi api(
  Future<http.Response> Function(http.Request r) handler, [
  List<http.Request>? log,
]) => HttpJobsApi(
  baseUrl: 'https://hs.test',
  send: (build) async {
    final r = build() as http.Request;
    log?.add(r);
    return handler(r);
  },
);

http.Response json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  test('list maps the wire format; the time is the Almaty wall clock whatever the phone zone is', () async {
    final log = <http.Request>[];
    final jobs = await api((r) async => json([job('assigned')]), log).list();
    expect(log.single.method, 'GET');
    expect(log.single.url.path, '/api/v1/pro/jobs');
    expect(jobs.single.status, JobStatus.assigned);
    expect(jobs.single.slot, DateTime(2026, 12, 8, 10));
    expect(jobs.single.address, 'Абая 10, 25');
    expect(jobs.single.nextActions, [JobAction.accept, JobAction.decline]);
    expect(
      jobs.single.hasMapPoint,
      isFalse,
    ); // no coordinates on this wire body
  });

  test('problem photos come from the job routes; only uploaded ones are listed', () async {
    final log = <http.Request>[];
    final photos = problemPhotosOf(
      api((r) async => r.url.path.endsWith('/view')
          ? json({'url': 'https://storage.test/x', 'expiresAt': '2026-12-08T10:05:00Z'})
          : json([
              {'id': 'p1', 'status': 'uploaded'},
              {'id': 'p2', 'status': 'requested'},
            ]), log),
    )!;
    expect(await photos.problemPhotos('j1'), ['p1']);
    expect(await photos.problemPhotoUrl('j1', 'p1'), 'https://storage.test/x');
    expect(log.map((r) => r.url.path), [
      '/api/v1/pro/jobs/j1/problem-photos',
      '/api/v1/pro/jobs/j1/problem-photos/p1/view',
    ]);
  });

  test(
    'a socket failure maps to the typed offline error, not a crash',
    () async {
      final a = api(
        (r) async => throw const SocketException('network unreachable'),
      );
      Object? caught;
      try {
        await a.list();
      } catch (e) {
        caught = e;
      }
      expect(caught, isA<JobsApiException>());
      expect((caught! as JobsApiException).offline, isTrue);
      expect((caught as JobsApiException).status, 0);
    },
  );

  test('an unreachable Identity during token refresh, or a timeout, is the offline error too', () async {
    for (final failure in <Exception>[IdentityNetworkException('refresh'), TimeoutException('slow')]) {
      await expectLater(
        api((r) async => throw failure).list(),
        throwsA(isA<JobsApiException>().having((e) => e.offline, 'offline', isTrue)),
      );
    }
  });

  test(
    'list maps the customer point when the server sends coordinates',
    () async {
      final jobs = await api(
        (r) async => json([
          {...job('accepted'), 'latitude': 43.2366, 'longitude': 76.9251},
        ]),
      ).list();
      expect(jobs.single.latitude, 43.2366);
      expect(jobs.single.longitude, 76.9251);
      expect(jobs.single.hasMapPoint, isTrue);
    },
  );

  test('every state of the server state machine is understood and offers only the next step', () async {
    const next = {
      'assigned': [JobAction.accept, JobAction.decline],
      'accepted': [JobAction.depart, JobAction.decline],
      'en_route': [JobAction.arrive],
      'arrived': [JobAction.start],
      'in_progress': [JobAction.complete],
      'completed': <JobAction>[],
    };
    for (final e in next.entries) {
      final jobs = await api((r) async => json([job(e.key)])).list();
      expect(jobs.single.nextActions, e.value, reason: e.key);
    }
  });

  test(
    'an action is a POST to the matching path and returns the server job',
    () async {
      final log = <http.Request>[];
      final a = api((r) async => json(job('accepted', version: 2)), log);
      final res = await a.act('j1', JobAction.accept) as Job;
      expect(log.single.method, 'POST');
      expect(log.single.url.path, '/api/v1/pro/jobs/j1/accept');
      expect(res.status, JobStatus.accepted);
      expect(res.version, 2);
      for (final (act, path) in [
        (JobAction.depart, 'depart'),
        (JobAction.arrive, 'arrive'),
        (JobAction.start, 'start'),
        (JobAction.complete, 'complete'),
      ]) {
        await a.act('j1', act);
        expect(log.last.url.path, '/api/v1/pro/jobs/j1/$path');
      }
    },
  );

  test(
    'decline: the server answers status declined and the job is handed back',
    () async {
      final res = await api((r) async => json(job('declined')))
          .act('j1', JobAction.decline);
      expect(res, isA<JobHandedBack>());
    },
  );

  test('problem answers become typed errors: not linked, invalid state, not found; unknown status is refused', () async {
    http.Response problem(int s, String c) => json({
      'code': c,
      'message': c,
      'correlationId': 'c-1',
      'timestamp': '2026-12-08T10:00:00Z',
    }, s);
    await expectLater(
      api((r) async => problem(403, 'not_a_specialist')).list(),
      throwsA(
        isA<JobsApiException>().having((e) => e.notLinked, 'notLinked', true),
      ),
    );
    await expectLater(
      api((r) async => problem(409, 'invalid_state'))
          .act('j1', JobAction.start),
      throwsA(
        isA<JobsApiException>().having(
          (e) => e.invalidState,
          'invalidState',
          true,
        ),
      ),
    );
    await expectLater(
      api((r) async => problem(404, 'booking_not_found'))
          .act('j1', JobAction.accept),
      throwsA(
        isA<JobsApiException>().having((e) => e.notFound, 'notFound', true),
      ),
    );
    await expectLater(
      api((r) async => http.Response('<html>cold start</html>', 502)).list(),
      throwsA(
        isA<JobsApiException>().having((e) => e.code, 'code', 'http_502'),
      ),
    );
    await expectLater(
      api((r) async => json([job('weird')])).list(),
      throwsA(isA<JobsApiException>()),
    );
  });

  Map<String, dynamic> est(String status) => {
    'id': 'e1',
    'bookingId': 'j1',
    'kind': 'extra',
    'title': 'Кабель',
    'amountTenge': 5000,
    'note': null,
    'status': status,
    'createdAt': '2026-12-08T10:00:00+05:00',
  };

  test('estimates: list, propose (201) and withdraw use the contract paths and body', () async {
    final log = <http.Request>[];
    final a = api(
      (r) async => r.method == 'POST' && !r.url.path.endsWith('withdraw')
          ? json(est('proposed'), 201)
          : json(r.method == 'GET' ? [est('approved')] : est('withdrawn')),
      log,
    );
    expect((await a.estimates('j1')).single.status, EstimateStatus.approved);
    final e = await a.propose(
      'j1',
      kind: EstimateKind.extra,
      title: 'Кабель',
      amountTenge: 5000,
    );
    expect(e.kind, EstimateKind.extra);
    expect(jsonDecode(log[1].body), {
      'kind': 'extra',
      'title': 'Кабель',
      'amountTenge': 5000,
    });
    expect((await a.withdraw('j1', 'e1')).status, EstimateStatus.withdrawn);
    expect(log.map((r) => '${r.method} ${r.url.path}'), [
      'GET /api/v1/pro/jobs/j1/estimates',
      'POST /api/v1/pro/jobs/j1/estimates',
      'POST /api/v1/pro/jobs/j1/estimates/e1/withdraw',
    ]);
  });

  test('estimate_required is distinguished from invalid_state', () async {
    await expectLater(
      api((r) async => json({'code': 'estimate_required'}, 409)).act('j1', JobAction.complete),
      throwsA(
        isA<JobsApiException>()
            .having((e) => e.estimateRequired, 'required', true)
            .having((e) => e.invalidState, 'invalidState', false),
      ),
    );
  });

  test('estimate_pending is distinguished from invalid_state', () async {
    await expectLater(
      api((r) async => json({'code': 'estimate_pending'}, 409))
          .act('j1', JobAction.complete),
      throwsA(
        isA<JobsApiException>()
            .having((e) => e.estimatePending, 'pending', true)
            .having((e) => e.invalidState, 'invalid', false),
      ),
    );
  });

  test('photos: reserve, confirm, list and view use the contract paths and wire fields', () async {
    final log = <http.Request>[];
    var n = 0;
    final a = api((r) async {
      n++;
      return switch (n) {
        1 => json({
          'photo': {
            'id': 'p1',
            'bookingId': 'j1',
            'kind': 'before',
            'contentType': 'image/jpeg',
            'sizeBytes': 1200,
            'status': 'requested',
            'createdAt': 'x',
          },
          'uploadUrl': 'https://s.test/u?sig=1',
          'expiresAt': '2026-12-08T10:05:00Z',
        }, 201),
        2 => json({
          'id': 'p1',
          'bookingId': 'j1',
          'kind': 'before',
          'contentType': 'image/jpeg',
          'sizeBytes': 1200,
          'status': 'uploaded',
          'createdAt': 'x',
        }),
        3 => json([
          {
            'id': 'p1',
            'bookingId': 'j1',
            'kind': 'after',
            'contentType': 'image/png',
            'sizeBytes': 5,
            'status': 'uploaded',
            'createdAt': 'x',
          },
        ]),
        _ => json({
          'url': 'https://s.test/g?sig=2',
          'expiresAt': '2026-12-08T10:05:00Z',
        }),
      };
    }, log);
    final r = await a.reservePhoto(
      'j1',
      kind: PhotoKind.before,
      contentType: 'image/jpeg',
      sizeBytes: 1200,
    );
    expect(r.uploadUrl, 'https://s.test/u?sig=1');
    expect(r.photo.status, PhotoStatus.requested);
    expect(jsonDecode(log.first.body), {
      'kind': 'before',
      'contentType': 'image/jpeg',
      'sizeBytes': 1200,
    });
    expect((await a.confirmPhoto('j1', 'p1')).status, PhotoStatus.uploaded);
    expect((await a.photos('j1')).single.kind, PhotoKind.after);
    expect(await a.photoViewUrl('j1', 'p1'), 'https://s.test/g?sig=2');
    expect(log.map((r) => '${r.method} ${r.url.path}'), [
      'POST /api/v1/pro/jobs/j1/photos',
      'POST /api/v1/pro/jobs/j1/photos/p1/confirm',
      'GET /api/v1/pro/jobs/j1/photos',
      'GET /api/v1/pro/jobs/j1/photos/p1/view',
    ]);
  });

  test('photo errors are distinguished', () async {
    await expectLater(
      api((r) async => json({'code': 'storage_not_configured'}, 503))
          .reservePhoto(
            'j1',
            kind: PhotoKind.before,
            contentType: 'image/png',
            sizeBytes: 1,
          ),
      throwsA(
        isA<JobsApiException>().having(
          (e) => e.storageUnavailable,
          'storage',
          true,
        ),
      ),
    );
    await expectLater(
      api((r) async => json({'code': 'photo_expired'}, 409))
          .confirmPhoto('j1', 'p1'),
      throwsA(
        isA<JobsApiException>().having((e) => e.photoExpired, 'expired', true),
      ),
    );
    await expectLater(
      api((r) async => json({'code': 'photo_limit'}, 409)).reservePhoto(
        'j1',
        kind: PhotoKind.before,
        contentType: 'image/png',
        sizeBytes: 1,
      ),
      throwsA(
        isA<JobsApiException>().having((e) => e.photoLimit, 'limit', true),
      ),
    );
  });
}
