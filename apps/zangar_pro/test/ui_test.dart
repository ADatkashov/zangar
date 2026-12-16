import 'dart:async';

import 'package:flutter/services.dart' show MethodCall, MethodChannel;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/jobs/jobs_api.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/dashboard_screen.dart';
import 'package:zangar_pro/ui/jobs_screen.dart';

Job job(
  JobStatus s, {
  String id = 'j1',
  DateTime? slot,
  DateTime? slotEnd,
  DateTime? startedAt,
  DateTime? acceptedAt,
  DateTime? enRouteAt,
  DateTime? arrivedAt,
  String title = 'Электрик',
  int version = 1,
  String? customerName,
  String? cancelReasonCategory,
  String? orderNumber,
}) => Job(
  id: id,
  status: s,
  serviceTitle: title,
  slot: slot ?? DateTime(2026, 12, 8, 10),
  slotEnd: slotEnd,
  startedAt: startedAt,
  acceptedAt: acceptedAt,
  enRouteAt: enRouteAt,
  arrivedAt: arrivedAt,
  street: 'Абая 10',
  apartment: '25',
  note: 'Домофон 25',
  version: version,
  customerName: customerName,
  cancelReasonCategory: cancelReasonCategory,
  orderNumber: orderNumber,
);

/// Server stand-in: holds jobs and applies the REAL transition table of the contract; tests can break it to simulate a race.
class FakeApi implements JobsApi {
  Feed feedData = const Feed(unread: 0, items: []);
  bool feedRead = false;

  @override
  Future<Feed> notifications() async => feedData;

  @override
  Future<void> markNotificationsRead() async => feedRead = true;

  FakeApi(this.jobs);
  List<Job> jobs;
  Object? listError;
  int listCalls = 0;
  final calls = <String>[];
  Completer<void>? gate;
  bool stale = false; // the next action answers 409 and the job is already completed server-side

  static const _next = {
    JobAction.accept: (JobStatus.assigned, JobStatus.accepted),
    JobAction.depart: (JobStatus.accepted, JobStatus.enRoute),
    JobAction.arrive: (JobStatus.enRoute, JobStatus.arrived),
    JobAction.start: (JobStatus.arrived, JobStatus.inProgress),
    JobAction.complete: (JobStatus.inProgress, JobStatus.completed),
  };

  final estimates_ = <Estimate>[];
  bool proposeFails = false;

  // photos: a tiny in-memory server
  final photos_ = <JobPhoto>[];
  Object? reserveError;
  Object? confirmError;
  int reserves = 0;

  @override
  Future<List<JobPhoto>> photos(String jobId) async => List.of(photos_);

  @override
  Future<PhotoReservation> reservePhoto(
    String jobId, {
    required PhotoKind kind,
    required String contentType,
    required int sizeBytes,
  }) async {
    calls.add('reserve:${kind.name}:$contentType:$sizeBytes');
    reserves++;
    if (reserveError != null) throw reserveError!;
    final p = JobPhoto(
      id: 'p$reserves',
      kind: kind,
      status: PhotoStatus.requested,
      sizeBytes: sizeBytes,
    );
    return PhotoReservation(
      photo: p,
      uploadUrl: 'https://storage.test/put/p$reserves',
      expiresAt: DateTime.now().add(const Duration(minutes: 5)),
    );
  }

  @override
  Future<JobPhoto> confirmPhoto(String jobId, String photoId) async {
    calls.add('confirm:$photoId');
    if (confirmError != null) throw confirmError!;
    final p = JobPhoto(
      id: photoId,
      kind: PhotoKind.before,
      status: PhotoStatus.uploaded,
      sizeBytes: 1000,
    );
    photos_.add(p);
    return p;
  }

  @override
  Future<String> photoViewUrl(String jobId, String photoId) async =>
      'https://storage.test/get/$photoId';

  @override
  Future<List<Estimate>> estimates(String jobId) async => List.of(estimates_);

  @override
  Future<Estimate> propose(
    String jobId, {
    required EstimateKind kind,
    required String title,
    required int amountTenge,
    String? note,
    List<EstimateLine> lines = const [],
  }) async {
    calls.add('propose:$title:$amountTenge');
    if (proposeFails) throw const JobsApiException(500, 'internal_error');
    if (estimates_.any((e) => e.status == EstimateStatus.proposed)) {
      throw const JobsApiException(409, 'estimate_pending');
    }
    final e = Estimate(
      id: 'e${estimates_.length + 1}',
      kind: kind,
      title: title,
      amountTenge: amountTenge,
      note: note,
      status: EstimateStatus.proposed,
      lines: lines,
    );
    estimates_.add(e);
    return e;
  }

  // workspace: profile / reviews / disputes / support (in-memory server stand-ins)
  ProMe meData = const ProMe(
    name: 'Тестовый мастер',
    partnerName: 'Тестовая компания',
    available: true,
    publishedReviews: 0,
    totalReviews: 0,
    completedJobs: 0,
  );
  Object? meError;
  final reviewsData = <ProReview>[];
  final disputesData = <ProDispute>[];
  final disputeMsgs = <String, List<ThreadMsg>>{};
  final supportData = <SupportReq>[];
  final supportMsgs = <String, List<ThreadMsg>>{};

  @override
  Future<ProMe> me() async {
    if (meError != null) throw meError!;
    return meData;
  }

  bool acceptInviteCalled = false;
  bool acceptClearsError = false;

  @override
  Future<ProMe> acceptInvite() async {
    acceptInviteCalled = true;
    calls.add('acceptInvite');
    if (acceptClearsError) meError = null;
    return meData;
  }

  @override
  Future<ProMe> setAvailability(bool available) async {
    calls.add('availability:$available');
    meData = ProMe(
      name: meData.name,
      partnerName: meData.partnerName,
      available: available,
      ratingAvg: meData.ratingAvg,
      publishedReviews: meData.publishedReviews,
      totalReviews: meData.totalReviews,
      completedJobs: meData.completedJobs,
    );
    return meData;
  }

  final scheduleData = <ProScheduleDay>[];

  @override
  Future<List<ProScheduleDay>> companySchedule() async => List.of(scheduleData);

  @override
  Future<List<ProReview>> reviews() async => List.of(reviewsData);

  @override
  Future<List<ProDispute>> disputes() async => List.of(disputesData);

  @override
  Future<List<ThreadMsg>> disputeMessages(String disputeId) async =>
      List.of(disputeMsgs[disputeId] ?? const []);

  @override
  Future<ThreadMsg> postDisputeMessage(
    String disputeId,
    String messageId,
    String body,
  ) async {
    calls.add('dispute-msg:$disputeId');
    final m = ThreadMsg(
      id: messageId,
      authorRole: 'pro',
      body: body,
      createdAt: DateTime(2026, 12, 8, 12),
    );
    disputeMsgs.putIfAbsent(disputeId, () => []).add(m);
    return m;
  }

  @override
  Future<List<SupportReq>> supportRequests() async => List.of(supportData);

  @override
  Future<SupportReq> createSupport(
    String id, {
    required String category,
    required String message,
    String? bookingId,
  }) async {
    calls.add('support-create:$category');
    final existing = supportData.where((r) => r.id == id);
    if (existing.isNotEmpty) return existing.first;
    final r = SupportReq(
      id: id,
      category: category,
      bookingId: bookingId,
      message: message,
      status: 'open',
      createdAt: DateTime(2026, 12, 8, 12),
    );
    supportData.add(r);
    return r;
  }

  @override
  Future<List<ThreadMsg>> supportMessages(String supportId) async =>
      List.of(supportMsgs[supportId] ?? const []);

  @override
  Future<ThreadMsg> postSupportMessage(
    String supportId,
    String messageId,
    String body,
  ) async {
    calls.add('support-msg:$supportId');
    final m = ThreadMsg(
      id: messageId,
      authorRole: 'pro',
      body: body,
      createdAt: DateTime(2026, 12, 8, 12),
    );
    supportMsgs.putIfAbsent(supportId, () => []).add(m);
    return m;
  }

  @override
  Future<SupportReq> rescheduleRequest(
    String jobId, {
    required String requestedSlotIso,
    String? reason,
  }) async {
    calls.add('reschedule:$jobId');
    final r = SupportReq(
      id: 'sr-reschedule-$jobId',
      category: 'order',
      bookingId: jobId,
      message: 'RESCHEDULE_REQUESTED $requestedSlotIso ${reason ?? ''}',
      status: 'open',
      createdAt: DateTime(2026, 12, 8, 12),
    );
    supportData.add(r);
    return r;
  }

  @override
  Future<SupportReq> problemReport(
    String jobId, {
    required String reasonCode,
    required String comment,
  }) async {
    calls.add('problem:$jobId:$reasonCode');
    final r = SupportReq(
      id: 'sr-problem-$jobId',
      category: 'order',
      bookingId: jobId,
      message: 'PROBLEM_REPORTED reason=$reasonCode $comment',
      status: 'open',
      createdAt: DateTime(2026, 12, 8, 12),
    );
    supportData.add(r);
    return r;
  }

  @override
  Future<Estimate> withdraw(String jobId, String estimateId) async {
    final i = estimates_.indexWhere((e) => e.id == estimateId);
    final o = estimates_[i];
    estimates_[i] = Estimate(
      id: o.id,
      kind: o.kind,
      title: o.title,
      amountTenge: o.amountTenge,
      status: EstimateStatus.withdrawn,
    );
    return estimates_[i];
  }

  Completer<void>? listGate;

  @override
  Future<List<Job>> list() async {
    listCalls++;
    if (listGate != null) await listGate!.future;
    if (listError != null) throw listError!;
    return jobs;
  }

  String? lastDeclineReason;
  String? lastDeclineComment;

  @override
  Future<Object> act(
    String id,
    JobAction action, {
    String? declineReason,
    String? declineComment,
  }) async {
    calls.add('${action.name}:$id');
    if (action == JobAction.decline) {
      lastDeclineReason = declineReason;
      lastDeclineComment = declineComment;
    }
    if (gate != null) await gate!.future;
    final i = jobs.indexWhere((j) => j.id == id);
    if (stale) {
      stale = false;
      jobs = [job(JobStatus.completed, id: id)];
      throw const JobsApiException(409, 'invalid_state');
    }
    final j = jobs[i];
    if (action == JobAction.decline) {
      if (j.status != JobStatus.assigned && j.status != JobStatus.accepted) {
        throw const JobsApiException(409, 'invalid_state');
      }
      jobs = [...jobs]..removeAt(i);
      return JobHandedBack(id);
    }
    if (action == JobAction.complete &&
        estimates_.any((e) => e.status == EstimateStatus.proposed)) {
      throw const JobsApiException(409, 'estimate_pending');
    }
    final t = _next[action]!;
    if (j.status != t.$1) throw const JobsApiException(409, 'invalid_state');
    final upd = job(t.$2, id: id, version: j.version + 1);
    jobs = [...jobs]..[i] = upd;
    return upd;
  }

  @override
  Future<CallSession> requestCall(String jobId) async {
    calls.add('call:$jobId');
    final j = jobs.firstWhere((x) => x.id == jobId);
    return CallSession(
      id: 'call-$jobId',
      bookingId: jobId,
      customerName: j.customerName,
      status: 'requested',
      mode: 'mock',
    );
  }
}

Future<void> pump(
  WidgetTester t,
  FakeApi api, {
  Size size = const Size(400, 800),
  double textScale = 1,
  String lang = 'ru',
  Brightness brightness = Brightness.light,
}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  t.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
  t.platformDispatcher.localesTestValue = [Locale(lang)];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(_Host(api: api));
  await t.pumpAndSettle();
}

class _Host extends StatelessWidget {
  const _Host({required this.api});
  final FakeApi api;

  // Same MaterialApp setup as ProApp, without the auth gate.
  @override
  Widget build(BuildContext context) => MaterialApp(
    key: ObjectKey(
      api,
    ), // a new app per pump: no navigator state leaks between scenarios
    debugShowCheckedModeBanner: false,
    theme: zangarLightTheme(),
    darkTheme: zangarDarkTheme(),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    localeResolutionCallback: (l, supported) => supported.firstWhere(
      (s) => s.languageCode == l?.languageCode,
      orElse: () => const Locale('ru'),
    ),
    home: JobsScreen(key: ObjectKey(api), api: api, onSignOut: () {}),
  );
}

/// Drags the first ListView up until [finder] sits inside the viewport (lazy lists at 320dp/200%).
Future<void> _dragIntoView(WidgetTester t, Finder finder) async {
  for (var i = 0; i < 30; i++) {
    final found = finder.evaluate();
    if (found.isNotEmpty) {
      final center = t.getCenter(finder);
      if (center.dy >= 0 &&
          center.dy < t.view.physicalSize.height / t.view.devicePixelRatio) {
        return;
      }
    }
    if (find.byType(ListView).evaluate().isEmpty) return;
    await t.drag(find.byType(ListView).first, const Offset(0, -200));
    await t.pumpAndSettle();
  }
}

void main() {
  testWidgets(
    'directions open after acceptance with the street and null coordinates',
    (t) async {
      final api = FakeApi([job(JobStatus.assigned)]);
      const channel = MethodChannel('kz.zangar.zangar_pro/directions');
      final messenger = t.binding.defaultBinaryMessenger;
      MethodCall? request;
      messenger.setMockMethodCallHandler(channel, (call) async {
        request = call;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await pump(t, api);
      await t.tap(find.byKey(const Key('job-j1')));
      await t.pumpAndSettle();
      final directions = find.byKey(const Key('job-directions'));
      expect(directions, findsNothing);

      await t.tap(find.byKey(const Key('action-accept')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('action-confirm')));
      await t.pumpAndSettle();
      await t.ensureVisible(directions);
      await t.tap(directions);
      await t.pumpAndSettle();
      expect(request?.method, 'openDirections');
      expect(request?.arguments, {
        'street': 'Абая 10',
        'latitude': null,
        'longitude': null,
      });
    },
  );

  testWidgets(
    'lists jobs from the server, active first, finished last, with status text',
    (t) async {
      final api = FakeApi([
        job(
          JobStatus.completed,
          id: 'done',
          title: 'Сантехник',
          slot: DateTime(2026, 12, 7, 9),
        ),
        job(
          JobStatus.assigned,
          id: 'new',
          slot: DateTime(2026, 12, 9, 9),
          orderNumber: 'Z-10458',
          customerName: 'Айнур М.',
        ),
      ]);
      await pump(t, api);
      expect(find.text('№ Z-10458'), findsOneWidget);
      expect(find.text('Айнур М.'), findsOneWidget);
      expect(find.text('Новый заказ'), findsOneWidget);
      expect(find.text('Выполнен'), findsOneWidget);
      final newY = t.getTopLeft(find.byKey(const Key('job-new'))).dy;
      final doneY = t.getTopLeft(find.byKey(const Key('job-done'))).dy;
      expect(newY, lessThan(doneY));
      expect(find.text('9 дек'), findsOneWidget);
      expect(find.text('09:00'), findsNWidgets(2));
    },
  );

  testWidgets('empty, error with retry, and not-linked states are explicit', (
    t,
  ) async {
    final api = FakeApi([]);
    await pump(t, api);
    expect(find.byKey(const Key('jobs-empty')), findsOneWidget);

    final bad = FakeApi([])
      ..listError = const JobsApiException(502, 'http_502');
    await pump(t, bad);
    expect(find.byKey(const Key('jobs-error')), findsOneWidget);
    bad
      ..listError = null
      ..jobs = [job(JobStatus.assigned)];
    await t.ensureVisible(find.byKey(const Key('jobs-error-retry')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('jobs-error-retry')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('job-j1')), findsOneWidget);

    final unlinked = FakeApi([])
      ..listError = const JobsApiException(403, 'not_a_specialist');
    await pump(t, unlinked);
    expect(find.byKey(const Key('not-linked')), findsOneWidget);
    expect(find.text('Ожидание подключения'), findsOneWidget);

    final offline = FakeApi([])
      ..listError = const JobsApiException(0, 'offline');
    await pump(t, offline);
    expect(find.byKey(const Key('jobs-offline')), findsOneWidget);
    expect(find.text('Нет подключения к интернету'), findsOneWidget);
  });

  testWidgets('waiting dashboard accepts the company invite then loads the profile', (t) async {
    final api = FakeApi([])
      ..meError = const JobsApiException(403, 'not_a_specialist')
      ..acceptClearsError = true;
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: DashboardScreen(key: ObjectKey(api), api: api),
    ));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('account-waiting')), findsOneWidget);
    await t.tap(find.text('Принять приглашение компании'));
    await t.pumpAndSettle();
    expect(api.acceptInviteCalled, isTrue);
    expect(api.calls, contains('acceptInvite'));
    expect(find.byKey(const Key('account-waiting')), findsNothing);
    // Ref 6: the just-linked success screen appears once, then continues to the dashboard.
    expect(find.byKey(const Key('linked-success')), findsOneWidget);
    await t.tap(find.byKey(const Key('linked-continue')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('linked-success')), findsNothing);
  });

  testWidgets('job detail shows the masked customer name; cancelled job shows only the reason category', (t) async {
    final api = FakeApi([
      job(JobStatus.assigned, id: 'jc1', customerName: 'Айгерим Н.'),
      job(JobStatus.cancelled, id: 'jc2', cancelReasonCategory: 'changed_plans'),
    ]);
    await pump(t, api);
    await t.tap(find.byKey(const Key('job-jc1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('job-customer')), findsOneWidget);
    expect(find.textContaining('Айгерим Н.'), findsWidgets);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('job-jc2')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('job-cancel-category')), findsOneWidget);
    expect(find.textContaining('Изменились планы'), findsWidgets);
  });

  testWidgets(
    'walks the whole job: accept, depart, arrive, start, complete; every step is a server call',
    (t) async {
      final api = FakeApi([job(JobStatus.assigned)]);
      await pump(t, api);
      await t.tap(find.byKey(const Key('job-j1')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('job-address')), findsOneWidget);
      expect(find.text('Абая 10, 25'), findsOneWidget);
      expect(find.byKey(const Key('job-progress')), findsNothing);
      for (final (key, label) in [
        ('action-accept', 'Принят'),
        ('action-depart', 'В пути'),
        ('action-arrive', 'На месте'),
        ('action-start', 'В работе'),
      ]) {
        await t.tap(find.byKey(Key(key)));
        await t.pumpAndSettle();
        expect(
          find.byKey(const Key('action-confirm')),
          findsOneWidget,
          reason: 'confirm dialog for $key',
        );
        await t.tap(find.byKey(const Key('action-confirm')));
        await t.pumpAndSettle();
        expect(
          t
              .widget<Text>(
                find.descendant(
                  of: find.byKey(const Key('job-status')),
                  matching: find.byType(Text),
                ),
              )
              .data,
          label,
        );
      }
      await t.tap(find.byKey(const Key('action-complete')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('final-continue')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('action-confirm')));
      await t.pumpAndSettle();
      expect(api.calls, [
        'accept:j1',
        'depart:j1',
        'arrive:j1',
        'start:j1',
        'complete:j1',
      ]);
      expect(
        find.byKey(const Key('job-done-title')),
        findsOneWidget,
      ); // success screen after completion
      expect(
        find.byKey(const Key('action-complete')),
        findsNothing,
      ); // nothing left to do on a finished job
      await t.tap(find.byKey(const Key('job-done-orders')));
      await t.pumpAndSettle();
      expect(find.text('Выполнен'), findsWidgets);
    },
  );

  testWidgets('a double tap sends the action once', (t) async {
    final api = FakeApi([job(JobStatus.assigned)])..gate = Completer<void>();
    await pump(t, api);
    await t.tap(find.byKey(const Key('job-j1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('action-accept')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('action-confirm')));
    await t.pump();
    await t.tap(find.byKey(const Key('action-confirm')), warnIfMissed: false);
    await t.pump();
    expect(api.calls, ['accept:j1']);
    api.gate!.complete();
    await t.pumpAndSettle();
    expect(api.calls, hasLength(1));
  });

  testWidgets(
    'decline asks for confirmation, hands the job back and returns to the list',
    (t) async {
      final api = FakeApi([job(JobStatus.assigned)]);
      await pump(t, api);
      await t.tap(find.byKey(const Key('job-j1')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('action-decline')));
      await t.pumpAndSettle();
      expect(find.text('Отказаться от заказа?'), findsOneWidget);
      await t.tap(find.byKey(const Key('decline-back')));
      await t.pumpAndSettle();
      expect(api.calls, isEmpty);
      await t.tap(find.byKey(const Key('action-decline')));
      await t.pumpAndSettle();
      expect(
        t.widget<FilledButton>(find.byKey(const Key('decline-confirm'))).onPressed,
        isNull,
      ); // a reason is required (ref 23)
      await t.tap(find.byKey(const Key('decline-reason-field')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('decline-reason-busy')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('decline-comment')), 'Все заняты');
      await t.tap(find.byKey(const Key('decline-confirm')));
      await t.pumpAndSettle();
      expect(api.calls, ['decline:j1']);
      expect(api.lastDeclineReason, 'busy');
      expect(api.lastDeclineComment, 'Все заняты');
      expect(find.byKey(const Key('jobs-empty')), findsOneWidget);
    },
  );

  testWidgets(
    'a stale job (409): the screen reloads the server state and says so instead of pretending',
    (t) async {
      final api = FakeApi([job(JobStatus.assigned)]);
      await pump(t, api);
      await t.tap(find.byKey(const Key('job-j1')));
      await t.pumpAndSettle();
      api.stale = true;
      await t.tap(find.byKey(const Key('action-accept')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('action-confirm')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('job-message')), findsOneWidget);
      expect(
        find.text('Статус заказа уже изменился. Мы обновили данные.'),
        findsOneWidget,
      );
      expect(
        t
            .widget<Text>(
              find.descendant(
                of: find.byKey(const Key('job-status')),
                matching: find.byType(Text),
              ),
            )
            .data,
        'Выполнен',
      );
    },
  );

  testWidgets(
    'Kazakh and English texts, dark theme and 200% text on a 320 px screen do not overflow',
    (t) async {
      for (final lang in ['kk', 'en']) {
        final api = FakeApi([job(JobStatus.accepted)]);
        await pump(
          t,
          api,
          lang: lang,
          size: const Size(320, 568),
          textScale: 2,
          brightness: Brightness.dark,
        );
        await _dragIntoView(t, find.byKey(const Key('job-j1')));
        await t.tap(find.byKey(const Key('job-j1')));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: lang);
        expect(find.byKey(const Key('action-depart')), findsOneWidget);
      }
    },
  );

  testWidgets(
    'price: propose on site, one open proposal, completion blocked by the server until the customer decides, withdraw frees it',
    (t) async {
      final api = FakeApi([job(JobStatus.arrived)]);
      await pump(t, api);
      await t.tap(find.byKey(const Key('job-j1')));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('propose-price')), 120);
      await Scrollable.ensureVisible(t.element(find.byKey(const Key('propose-price'))), alignment: 0.25);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('propose-price')), findsOneWidget);

      await t.tap(find.byKey(const Key('propose-price')));
      await t.pumpAndSettle();
      await t.tap(
        find.byKey(const Key('est-send')),
      ); // no line items yet: rejected locally, nothing is sent
      await t.pumpAndSettle();
      expect(find.text('Добавьте хотя бы одну позицию'), findsOneWidget);
      expect(api.calls, isEmpty);
      await t.enterText(find.byKey(const Key('est-title')), 'Замена розетки');
      await t.tap(find.byKey(const Key('est-add-line')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('line-title')), 'Замена розетки');
      await t.enterText(find.byKey(const Key('line-price')), '12000');
      await t.tap(find.byKey(const Key('line-save')));
      await t.pumpAndSettle();
      expect(
        t.widget<Text>(find.byKey(const Key('est-total'))).data,
        '12 000 ₸',
      );
      await t.tap(find.byKey(const Key('est-send')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('est-preview-send')), findsOneWidget); // ref 41 preview before sending
      await t.tap(find.byKey(const Key('est-preview-send')));
      await t.pumpAndSettle();
      expect(api.calls, ['propose:Замена розетки:12000']);
      expect(find.text('Ждёт решения клиента'), findsOneWidget);
      expect(find.text('Ожидание согласования'), findsOneWidget);
      expect(
        find.byKey(const Key('propose-price')),
        findsNothing,
      ); // one open proposal at a time

      await t.tap(find.byKey(const Key('action-start')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('action-confirm')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('action-complete')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('final-continue')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('action-confirm')));
      await t.pumpAndSettle();
      expect(
        find.text(
          'Клиент ещё не ответил по цене. Завершить работу можно после его решения.',
        ),
        findsOneWidget,
      );
      await t.scrollUntilVisible(find.byKey(const Key('job-status')), -200);
      expect(find.byKey(const Key('job-status')), findsOneWidget);

      await t.scrollUntilVisible(find.byKey(const Key('withdraw-e1')), 100);
      await t.ensureVisible(find.byKey(const Key('withdraw-e1')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('withdraw-e1')));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.text('Отозвано'), -100);
      expect(find.text('Отозвано'), findsOneWidget);
      await t.scrollUntilVisible(find.byKey(const Key('propose-price')), 100);
      expect(find.byKey(const Key('propose-price')), findsOneWidget);
      await t.tap(find.byKey(const Key('action-complete')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('final-continue')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('action-confirm')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('job-done-title')), findsOneWidget);
    },
  );

  testWidgets(
    'price: a failed proposal shows an error and keeps the form reachable',
    (t) async {
      final api = FakeApi([job(JobStatus.inProgress)])..proposeFails = true;
      await pump(t, api);
      await t.tap(find.byKey(const Key('job-j1')));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('propose-price')), 120);
      await Scrollable.ensureVisible(t.element(find.byKey(const Key('propose-price'))), alignment: 0.25);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('propose-price')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('est-title')), 'Кабель');
      await t.tap(find.byKey(const Key('est-add-line')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('line-title')), 'Кабель');
      await t.enterText(find.byKey(const Key('line-price')), '5000');
      await t.tap(find.byKey(const Key('line-save')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('est-send')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('est-preview-send')), findsOneWidget); // ref 41 preview before sending
      await t.tap(find.byKey(const Key('est-preview-send')));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('Не удалось отправить цену. Попробуйте ещё раз.'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      expect(
        find.text('Не удалось отправить цену. Попробуйте ещё раз.'),
        findsOneWidget,
      );
      await t.tap(find.byType(BackButton).first);
      await t.pumpAndSettle();
      expect(
        find.byKey(const Key('est-send')),
        findsOneWidget,
      ); // the editor stays reachable after a failure
    },
  );

  testWidgets('price: not offered before arrival', (t) async {
    await pump(t, FakeApi([job(JobStatus.accepted)]));
    await t.tap(find.byKey(const Key('job-j1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('propose-price')), findsNothing);
  });

  for (final lang in ['kk', 'en']) {
    testWidgets('price form fits 320dp at 200% text, $lang, dark', (t) async {
      final api = FakeApi([job(JobStatus.arrived)]);
      await pump(
        t,
        api,
        size: const Size(320, 568),
        textScale: 2,
        lang: lang,
        brightness: Brightness.dark,
      );
      await _dragIntoView(t, find.byKey(const Key('job-j1')));
      await t.tap(find.byKey(const Key('job-j1')));
      await t.pumpAndSettle();
      await _dragIntoView(t, find.byKey(const Key('propose-price')));
      await t.ensureVisible(find.byKey(const Key('propose-price')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('propose-price')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(
        find.byKey(const Key('est-title')),
        findsOneWidget,
        reason: 'the form opened',
      );
    });
  }
}
