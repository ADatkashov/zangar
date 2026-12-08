import 'dart:async';

import 'package:flutter/services.dart' show MethodCall, MethodChannel;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/jobs/jobs_api.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/jobs_screen.dart';

Job job(JobStatus s, {String id = 'j1', DateTime? slot, String title = 'Электрик', int version = 1}) => Job(
      id: id, status: s, serviceTitle: title, slot: slot ?? DateTime(2026, 12, 8, 10), street: 'Абая 10', apartment: '25', note: 'Домофон 25', version: version);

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
  Future<PhotoReservation> reservePhoto(String jobId, {required PhotoKind kind, required String contentType, required int sizeBytes}) async {
    calls.add('reserve:${kind.name}:$contentType:$sizeBytes');
    reserves++;
    if (reserveError != null) throw reserveError!;
    final p = JobPhoto(id: 'p$reserves', kind: kind, status: PhotoStatus.requested, sizeBytes: sizeBytes);
    return PhotoReservation(photo: p, uploadUrl: 'https://storage.test/put/p$reserves', expiresAt: DateTime.now().add(const Duration(minutes: 5)));
  }

  @override
  Future<JobPhoto> confirmPhoto(String jobId, String photoId) async {
    calls.add('confirm:$photoId');
    if (confirmError != null) throw confirmError!;
    final p = JobPhoto(id: photoId, kind: PhotoKind.before, status: PhotoStatus.uploaded, sizeBytes: 1000);
    photos_.add(p);
    return p;
  }

  @override
  Future<String> photoViewUrl(String jobId, String photoId) async => 'https://storage.test/get/$photoId';

  @override
  Future<List<Estimate>> estimates(String jobId) async => List.of(estimates_);

  @override
  Future<Estimate> propose(String jobId, {required EstimateKind kind, required String title, required int amountTenge, String? note}) async {
    calls.add('propose:$title:$amountTenge');
    if (proposeFails) throw const JobsApiException(500, 'internal_error');
    if (estimates_.any((e) => e.status == EstimateStatus.proposed)) throw const JobsApiException(409, 'estimate_pending');
    final e = Estimate(id: 'e${estimates_.length + 1}', kind: kind, title: title, amountTenge: amountTenge, note: note, status: EstimateStatus.proposed);
    estimates_.add(e);
    return e;
  }

  @override
  Future<Estimate> withdraw(String jobId, String estimateId) async {
    final i = estimates_.indexWhere((e) => e.id == estimateId);
    final o = estimates_[i];
    estimates_[i] = Estimate(id: o.id, kind: o.kind, title: o.title, amountTenge: o.amountTenge, status: EstimateStatus.withdrawn);
    return estimates_[i];
  }

  @override
  Future<List<Job>> list() async {
    listCalls++;
    if (listError != null) throw listError!;
    return jobs;
  }

  @override
  Future<Object> act(String id, JobAction action) async {
    calls.add('${action.name}:$id');
    if (gate != null) await gate!.future;
    final i = jobs.indexWhere((j) => j.id == id);
    if (stale) {
      stale = false;
      jobs = [job(JobStatus.completed, id: id)];
      throw const JobsApiException(409, 'invalid_state');
    }
    final j = jobs[i];
    if (action == JobAction.decline) {
      if (j.status != JobStatus.assigned && j.status != JobStatus.accepted) throw const JobsApiException(409, 'invalid_state');
      jobs = [...jobs]..removeAt(i);
      return JobHandedBack(id);
    }
    if (action == JobAction.complete && estimates_.any((e) => e.status == EstimateStatus.proposed)) {
      throw const JobsApiException(409, 'estimate_pending');
    }
    final t = _next[action]!;
    if (j.status != t.$1) throw const JobsApiException(409, 'invalid_state');
    final upd = job(t.$2, id: id, version: j.version + 1);
    jobs = [...jobs]..[i] = upd;
    return upd;
  }
}

Future<void> pump(WidgetTester t, FakeApi api,
    {Size size = const Size(400, 800), double textScale = 1, String lang = 'ru', Brightness brightness = Brightness.light}) async {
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
        key: ObjectKey(api), // a new app per pump: no navigator state leaks between scenarios
        debugShowCheckedModeBanner: false,
        theme: zangarLightTheme(),
        darkTheme: zangarDarkTheme(),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        localeResolutionCallback: (l, supported) => supported.firstWhere((s) => s.languageCode == l?.languageCode, orElse: () => const Locale('ru')),
        home: JobsScreen(key: ObjectKey(api), api: api, onSignOut: () {}),
      );
}

void main() {
  testWidgets('directions open after acceptance with the street only', (t) async {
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
    await t.ensureVisible(directions);
    await t.tap(directions);
    await t.pumpAndSettle();
    expect(request?.method, 'openDirections');
    expect(request?.arguments, 'Абая 10');
  });


  testWidgets('lists jobs from the server, active first, finished last, with status text', (t) async {
    final api = FakeApi([
      job(JobStatus.completed, id: 'done', title: 'Сантехник', slot: DateTime(2026, 12, 7, 9)),
      job(JobStatus.assigned, id: 'new', slot: DateTime(2026, 12, 9, 9)),
    ]);
    await pump(t, api);
    expect(find.text('Новый заказ'), findsOneWidget);
    expect(find.text('Выполнен'), findsOneWidget);
    final newY = t.getTopLeft(find.byKey(const Key('job-new'))).dy;
    final doneY = t.getTopLeft(find.byKey(const Key('job-done'))).dy;
    expect(newY, lessThan(doneY));
    expect(find.text('9 дек, 09:00'), findsOneWidget);
  });

  testWidgets('empty, error with retry, and not-linked states are explicit', (t) async {
    final api = FakeApi([]);
    await pump(t, api);
    expect(find.byKey(const Key('jobs-empty')), findsOneWidget);

    final bad = FakeApi([])..listError = const JobsApiException(502, 'http_502');
    await pump(t, bad);
    expect(find.byKey(const Key('jobs-error')), findsOneWidget);
    bad
      ..listError = null
      ..jobs = [job(JobStatus.assigned)];
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('job-j1')), findsOneWidget);

    final unlinked = FakeApi([])..listError = const JobsApiException(403, 'not_a_specialist');
    await pump(t, unlinked);
    expect(find.byKey(const Key('not-linked')), findsOneWidget);
    expect(find.text('Аккаунт мастера не привязан'), findsOneWidget);
  });

  testWidgets('walks the whole job: accept, depart, arrive, start, complete; every step is a server call', (t) async {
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
      ('action-complete', 'Выполнен'),
    ]) {
      await t.tap(find.byKey(Key(key)));
      await t.pumpAndSettle();
      expect(t.widget<Text>(find.descendant(of: find.byKey(const Key('job-status')), matching: find.byType(Text))).data, label);
    }
    expect(api.calls, ['accept:j1', 'depart:j1', 'arrive:j1', 'start:j1', 'complete:j1']);
    final step = t.widget<Semantics>(find.byKey(const Key('job-step-completed')));
    expect(step.properties.selected, isTrue);
    expect(find.byKey(const Key('action-complete')), findsNothing); // nothing left to do on a finished job
  });

  testWidgets('a double tap sends the action once', (t) async {
    final api = FakeApi([job(JobStatus.assigned)])..gate = Completer<void>();
    await pump(t, api);
    await t.tap(find.byKey(const Key('job-j1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('action-accept')));
    await t.pump();
    await t.tap(find.byKey(const Key('action-accept')), warnIfMissed: false);
    await t.pump();
    expect(api.calls, ['accept:j1']);
    api.gate!.complete();
    await t.pumpAndSettle();
    expect(api.calls, hasLength(1));
  });

  testWidgets('decline asks for confirmation, hands the job back and returns to the list', (t) async {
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
    await t.tap(find.byKey(const Key('decline-confirm')));
    await t.pumpAndSettle();
    expect(api.calls, ['decline:j1']);
    expect(find.byKey(const Key('jobs-empty')), findsOneWidget);
  });

  testWidgets('a stale job (409): the screen reloads the server state and says so instead of pretending', (t) async {
    final api = FakeApi([job(JobStatus.assigned)]);
    await pump(t, api);
    await t.tap(find.byKey(const Key('job-j1')));
    await t.pumpAndSettle();
    api.stale = true;
    await t.tap(find.byKey(const Key('action-accept')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('job-message')), findsOneWidget);
    expect(find.text('Статус заказа уже изменился. Мы обновили данные.'), findsOneWidget);
    expect(t.widget<Text>(find.descendant(of: find.byKey(const Key('job-status')), matching: find.byType(Text))).data, 'Выполнен');
  });

  testWidgets('Kazakh and English texts, dark theme and 200% text on a 320 px screen do not overflow', (t) async {
    for (final lang in ['kk', 'en']) {
      final api = FakeApi([job(JobStatus.accepted)]);
      await pump(t, api, lang: lang, size: const Size(320, 568), textScale: 2, brightness: Brightness.dark);
      await t.tap(find.byKey(const Key('job-j1')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: lang);
      expect(find.byKey(const Key('action-depart')), findsOneWidget);
    }
  });

  testWidgets('price: propose on site, one open proposal, completion blocked by the server until the customer decides, withdraw frees it', (t) async {
    final api = FakeApi([job(JobStatus.arrived)]);
    await pump(t, api);
    await t.tap(find.byKey(const Key('job-j1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('propose-price')), findsOneWidget);

    await t.tap(find.byKey(const Key('propose-price')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('est-send'))); // empty form is rejected locally, nothing is sent
    await t.pumpAndSettle();
    expect(find.text('Укажите, что за работа'), findsOneWidget);
    expect(find.text('Сумма от 1 до 10 000 000'), findsOneWidget);
    expect(api.calls, isEmpty);
    await t.enterText(find.byKey(const Key('est-title')), 'Замена розетки');
    await t.enterText(find.byKey(const Key('est-amount')), '12000');
    await t.tap(find.byKey(const Key('est-send')));
    await t.pumpAndSettle();
    expect(api.calls, ['propose:Замена розетки:12000']);
    expect(find.text('Ждёт решения клиента'), findsOneWidget);
    expect(find.byKey(const Key('propose-price')), findsNothing); // one open proposal at a time

    await t.tap(find.byKey(const Key('action-start')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('action-complete')));
    await t.pumpAndSettle();
    expect(find.text('Клиент ещё не ответил по цене. Завершить работу можно после его решения.'), findsOneWidget);
    expect(find.byKey(const Key('job-status')), findsOneWidget);

    await t.scrollUntilVisible(find.byKey(const Key('withdraw-e1')), 100);
    await t.ensureVisible(find.byKey(const Key('withdraw-e1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('withdraw-e1')));
    await t.pumpAndSettle();
    expect(find.text('Отозвано'), findsOneWidget);
    expect(find.byKey(const Key('propose-price')), findsOneWidget);
    await t.tap(find.byKey(const Key('action-complete')));
    await t.pumpAndSettle();
    expect(find.text('Выполнен'), findsWidgets);
  });

  testWidgets('price: a failed proposal shows an error and keeps the form reachable', (t) async {
    final api = FakeApi([job(JobStatus.inProgress)])..proposeFails = true;
    await pump(t, api);
    await t.tap(find.byKey(const Key('job-j1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('propose-price')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('est-title')), 'Кабель');
    await t.enterText(find.byKey(const Key('est-amount')), '5000');
    await t.tap(find.byKey(const Key('est-send')));
    await t.pumpAndSettle();
    expect(find.text('Не удалось отправить цену. Попробуйте ещё раз.'), findsOneWidget);
    expect(find.byKey(const Key('propose-price')), findsOneWidget);
  });

  testWidgets('price: not offered before arrival', (t) async {
    await pump(t, FakeApi([job(JobStatus.accepted)]));
    await t.tap(find.byKey(const Key('job-j1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('propose-price')), findsNothing);
  });

  for (final lang in ['kk', 'en']) {
    testWidgets('price form fits 320dp at 200% text, $lang, dark', (t) async {
      final api = FakeApi([job(JobStatus.arrived)]);
      await pump(t, api, size: const Size(320, 568), textScale: 2, lang: lang, brightness: Brightness.dark);
      await t.tap(find.byKey(const Key('job-j1')));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('propose-price')), 100, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(find.byKey(const Key('propose-price')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('propose-price')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.byKey(const Key('est-title')), findsOneWidget, reason: 'the form opened');
    });
  }
}
