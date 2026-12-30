import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/jobs/photo_io.dart';
import 'package:zangar_pro/ui/dashboard_screen.dart';
import 'package:zangar_pro/ui/dashboard_states.dart';
import 'package:zangar_pro/ui/disputes_screen.dart';
import 'package:zangar_pro/ui/job_screen.dart';
import 'package:zangar_pro/ui/jobs_screen.dart';
import 'package:zangar_pro/ui/notifications_screen.dart';
import 'package:zangar_pro/ui/photos_section.dart';
import 'package:zangar_pro/ui/reviews_screen.dart';
import 'package:zangar_pro/ui/schedule_screen.dart';
import 'package:zangar_pro/ui/support_screen.dart';
import 'package:zangar_pro/ui/thread_view.dart';

import 'support/fake_jobs.dart' show job;
import 'support/scripted_api.dart';

/// Screen x state coverage (see design/verification/pro/STATE_COVERAGE.md): loading, empty,
/// error + retry, offline, success after retry, 401 (no loop), failed refresh keeps data.
Future<void> pumpApp(WidgetTester t, Widget home, {String lang = 'ru'}) async {
  t.view.physicalSize = const Size(800, 1600);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [Locale(lang)];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      localeResolutionCallback: (l, s) => s.firstWhere((x) => x.languageCode == l?.languageCode, orElse: () => const Locale('ru')),
      home: Scaffold(body: home),
    ),
  );
}

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

class Case {
  const Case(this.name, this.build, this.endpoint, {this.seed, this.seedEmpty, this.dataFinder, this.emptyKey, this.errorKey, this.offlineKey});
  final String name;
  final Widget Function(ScriptedApi) build;
  final String endpoint;
  final void Function(ScriptedApi)? seed;
  final void Function(ScriptedApi)? seedEmpty;
  final Finder Function()? dataFinder;
  final String? emptyKey;
  final String? errorKey;
  final String? offlineKey;
}

final review = ProReview(
  id: 'r1', bookingId: 'b1', orderNumber: 'Z-1001', serviceTitle: 'Ремонт смесителя', rating: 5,
  comment: 'Отлично', quality: true, published: false, createdAt: DateTime(2026, 12, 8, 10),
);
final dispute = ProDispute(
  id: 'd1', bookingId: 'b1', orderNumber: 'Z-1002', serviceTitle: 'Ремонт смесителя', slot: DateTime(2026, 12, 7, 9),
  reason: 'quality', description: 'Не устраивает качество', status: 'open', createdAt: DateTime(2026, 12, 8, 10),
);

final cases = <Case>[
  Case('jobs', (a) => JobsScreen(api: a), 'list',
      seed: (a) => a.jobs = [job(JobStatus.assigned, title: 'Электрик-тест')],
      seedEmpty: (a) => a.jobs = [],
      dataFinder: () => find.text('Электрик-тест'),
      emptyKey: 'jobs-empty', errorKey: 'jobs-error', offlineKey: 'jobs-offline'),
  Case('dashboard', (a) => DashboardScreen(api: a), 'me',
      dataFinder: () => find.byKey(const Key('availability-switch')),
      errorKey: 'dashboard-error', offlineKey: 'dashboard-offline'),
  Case('schedule', (a) => ScheduleScreen(api: a), 'me',
      dataFinder: () => find.byKey(const Key('schedule-mode-month')),
      errorKey: 'schedule-error', offlineKey: 'schedule-offline'),
  Case('reviews', (a) => ReviewsScreen(api: a), 'reviews',
      seed: (a) => a.reviewsData.add(review),
      dataFinder: () => find.textContaining('Ремонт смесителя'),
      emptyKey: 'reviews-empty', errorKey: 'reviews-error'),
  Case('disputes', (a) => DisputesScreen(api: a), 'disputes',
      seed: (a) => a.disputesData.add(dispute),
      dataFinder: () => find.textContaining('Не устраивает качество'),
      emptyKey: 'disputes-empty', errorKey: 'disputes-error'),
  Case('support list', (a) => SupportScreen(api: a), 'support',
      seed: (a) => a.supportData.add(SupportReq(id: 's1', category: 'order', message: 'Тест-обращение', status: 'open', createdAt: DateTime(2026, 12, 8, 12))),
      dataFinder: () => find.textContaining('Тест-обращение'),
      emptyKey: 'support-empty', errorKey: 'support-error'),
  Case('support thread', (a) => ThreadView(load: () => a.supportMessages('s1'), post: (i, b) async {}), 'supportMessages',
      seed: (a) => a.supportMsgs['s1'] = [ThreadMsg(id: 'm1', authorRole: 'support', body: 'Тест-ответ', createdAt: DateTime(2026, 12, 8, 12))],
      dataFinder: () => find.text('Тест-ответ')),
  Case('notifications', (a) => ProNotificationsScreen(load: a.notifications, markRead: a.markNotificationsRead, api: a), 'notifications',
      seed: (a) => a.feedData = Feed(unread: 0, items: [FeedItem(id: 1, bookingId: 'o1', serviceTitle: 'Тест-уведомление', action: 'assign', status: 'pending', at: CityTime.now(), read: true)]),
      dataFinder: () => find.textContaining('Тест-уведомление'),
      emptyKey: 'notifications-empty', errorKey: 'notifications-failed'),
];

class _NoPicker implements PhotoPicker {
  @override
  Future<PickedPhoto?> pick(PhotoSource source) async => null;
}

class _NoUploader implements PhotoUploader {
  @override
  Future<void> put(String url, Uint8List bytes, String contentType, void Function(double) onProgress) async {}
}

void expectNoRawError() {
  for (final raw in ['Exception', 'JobsApiException', 'internal_error', 'http_', 'offline\'', '500']) {
    expect(find.textContaining(raw), findsNothing, reason: 'raw error text "$raw" leaked to the UI');
  }
}

Finder retryButton() => find.text('Повторить');

Future<void> pullToRefresh(WidgetTester t) async {
  await t.fling(find.byType(Scrollable).first, const Offset(0, 500), 1500);
  await settle(t);
}

void main() {
  for (final c in cases) {
    group('state coverage: ${c.name}', () {
      testWidgets('loading shows a skeleton (no empty/error flash), then data', (t) async {
        final api = ScriptedApi();
        c.seed?.call(api);
        api.gates[c.endpoint] = Completer<void>();
        await pumpApp(t, c.build(api));
        await t.pump(const Duration(milliseconds: 50));
        expect(c.name == 'dashboard' ? find.byType(DashboardLoadingSkeleton) : find.byType(ZSkeleton), findsWidgets);
        if (c.emptyKey != null) expect(find.byKey(Key(c.emptyKey!)), findsNothing);
        if (c.errorKey != null) expect(find.byKey(Key(c.errorKey!)), findsNothing);
        api.gates.remove(c.endpoint)!.complete();
        await settle(t);
        if (c.dataFinder != null) expect(c.dataFinder!(), findsWidgets);
        expect(find.byType(ZSkeleton), findsNothing);
        expect(find.byType(DashboardLoadingSkeleton), findsNothing);
      });

      if (c.emptyKey != null) {
        testWidgets('empty is an honest empty state', (t) async {
          final api = ScriptedApi();
          c.seedEmpty?.call(api);
          await pumpApp(t, c.build(api));
          await settle(t);
          expect(find.byKey(Key(c.emptyKey!)), findsOneWidget);
          expectNoRawError();
        });
      }

      testWidgets('server error: localized, no raw text, retry reloads, success after retry', (t) async {
        final api = ScriptedApi();
        c.seed?.call(api);
        api.fail[c.endpoint] = ScriptedApi.server;
        await pumpApp(t, c.build(api));
        await settle(t);
        if (c.errorKey != null) expect(find.byKey(Key(c.errorKey!)), findsOneWidget);
        expect(find.textContaining('загрузить заказы'), findsNothing, reason: 'the generic title is not about jobs');
        expect(find.byType(SnackBar), findsNothing, reason: 'a first load has its own error page');
        expect(retryButton(), findsWidgets);
        expectNoRawError();
        final before = api.hits[c.endpoint]!;
        api.fail.remove(c.endpoint);
        await t.tap(retryButton().first);
        await settle(t);
        expect(api.hits[c.endpoint], greaterThan(before));
        if (c.dataFinder != null) expect(c.dataFinder!(), findsWidgets);
        if (c.errorKey != null) expect(find.byKey(Key(c.errorKey!)), findsNothing);
      });

      testWidgets('offline is distinct from a server error and retry works', (t) async {
        final api = ScriptedApi();
        c.seed?.call(api);
        api.fail[c.endpoint] = ScriptedApi.offline;
        await pumpApp(t, c.build(api));
        await settle(t);
        expect(find.text('Нет подключения к интернету'), findsOneWidget);
        expect(find.text('Не удалось загрузить данные'), findsNothing);
        expectNoRawError();
        api.fail.remove(c.endpoint);
        await t.tap(retryButton().first);
        await settle(t);
        if (c.dataFinder != null) expect(c.dataFinder!(), findsWidgets);
        expect(find.text('Нет подключения к интернету'), findsNothing);
      });

      testWidgets('401 shows a retryable error and does not loop', (t) async {
        final api = ScriptedApi();
        c.seed?.call(api);
        api.fail[c.endpoint] = const JobsApiException(401, 'http_401');
        await pumpApp(t, c.build(api));
        await settle(t);
        expect(retryButton(), findsWidgets);
        expectNoRawError();
        await t.pump(const Duration(seconds: 5));
        expect(api.hits[c.endpoint], 1, reason: 'a 401 must not trigger automatic reload loops');
      });

      if (c.dataFinder != null && c.name != 'support thread') {
        for (final (error, message) in [
          (ScriptedApi.server, 'Не удалось обновить данные'),
          (ScriptedApi.offline, 'Нет подключения к интернету'),
        ]) {
          testWidgets('failed pull-to-refresh keeps the loaded data and says: $message', (t) async {
            final api = ScriptedApi();
            c.seed?.call(api);
            await pumpApp(t, c.build(api));
            await settle(t);
            expect(c.dataFinder!(), findsWidgets);
            await pullToRefresh(t);
            expect(find.byType(SnackBar), findsNothing, reason: 'a successful refresh is silent');
            api.fail[c.endpoint] = error;
            await pullToRefresh(t);
            expect(api.hits[c.endpoint], greaterThan(2), reason: 'refresh must hit the API');
            expect(c.dataFinder!(), findsWidgets, reason: 'a failed refresh wiped the loaded data');
            expect(find.widgetWithText(SnackBar, message), findsOneWidget);
            expectNoRawError();
          });
        }
      }

      if (c.name == 'jobs') {
        testWidgets('failed pull-to-refresh keeps the loaded data', (t) async {
          final api = ScriptedApi();
          c.seed?.call(api);
          await pumpApp(t, c.build(api));
          await settle(t);
          api.fail[c.endpoint] = ScriptedApi.server;
          await pullToRefresh(t);
          expect(api.hits[c.endpoint], greaterThan(1), reason: 'refresh must hit the API');
          expect(c.dataFinder!(), findsWidgets, reason: 'a failed refresh wiped the loaded data');
        });
      }
    });
  }

  testWidgets('support thread: a failed reload after sending keeps the messages and says so', (t) async {
    final api = ScriptedApi();
    api.supportMsgs['s1'] = [ThreadMsg(id: 'm1', authorRole: 'support', body: 'Тест-ответ', createdAt: DateTime(2026, 12, 8, 12))];
    await pumpApp(t, ThreadView(load: () => api.supportMessages('s1'), post: (i, b) async {}));
    await settle(t);
    api.fail['supportMessages'] = ScriptedApi.server;
    await t.enterText(find.byKey(const Key('thread-input')), 'привет');
    await t.tap(find.byKey(const Key('thread-send')));
    await settle(t);
    expect(api.hits['supportMessages'], 2);
    expect(find.text('Тест-ответ'), findsOneWidget);
    expect(find.widgetWithText(SnackBar, 'Не удалось обновить данные'), findsOneWidget);
    expectNoRawError();
  });

  testWidgets('support thread: resending after a lost answer keeps the message id', (t) async {
    final api = ScriptedApi();
    final ids = <String>[];
    var lost = true;
    await pumpApp(
      t,
      ThreadView(
        load: () => api.supportMessages('s1'),
        post: (id, body) async {
          ids.add('$id $body');
          if (lost) throw Exception('answer lost');
        },
      ),
    );
    await settle(t);
    Future<void> send(String text) async {
      await t.enterText(find.byKey(const Key('thread-input')), text);
      await t.tap(find.byKey(const Key('thread-send')));
      await settle(t);
    }

    await send('привет');
    lost = false;
    await send('привет');
    await send('привет');
    expect(ids[0], ids[1], reason: 'the retry is the same message');
    expect(ids[2], isNot(ids[1]), reason: 'a new message after success');
  });

  testWidgets('dashboard: a failed silent auto-refresh shows nothing', (t) async {
    final api = ScriptedApi();
    await pumpApp(t, DashboardScreen(api: api, autoRefreshInterval: const Duration(seconds: 30)));
    await settle(t);
    api.fail['me'] = ScriptedApi.server;
    await t.pump(const Duration(seconds: 30));
    await settle(t);
    expect(api.hits['me'], 2);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byKey(const Key('availability-switch')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  for (final (lang, title) in [('ru', 'Не удалось загрузить данные'), ('kk', 'Деректер жүктелмеді'), ('en', 'Could not load data')]) {
    testWidgets('generic load-failed title is neutral ($lang)', (t) async {
      final api = ScriptedApi()..fail['reviews'] = ScriptedApi.server;
      await pumpApp(t, ReviewsScreen(api: api), lang: lang);
      await settle(t);
      expect(find.text(title), findsOneWidget);
    });
  }

  group('state coverage: job details actions', () {
    Future<ScriptedApi> openJob(WidgetTester t, Object err, {bool keepJob = true}) async {
      final api = ScriptedApi([job(JobStatus.assigned)]);
      await pumpApp(t, Builder(builder: (c) => TextButton(
        key: const Key('open'),
        onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => JobScreen(job: job(JobStatus.assigned), api: api))),
        child: const Text('open'),
      )));
      await t.tap(find.byKey(const Key('open')));
      await settle(t);
      api.actError = err;
      if (!keepJob) api.jobs = [];
      await t.tap(find.byKey(const Key('action-accept')));
      await settle(t);
      await t.tap(find.byKey(const Key('action-confirm')));
      await settle(t);
      return api;
    }

    testWidgets('403 on an action shows a localized failure, no raw text', (t) async {
      await openJob(t, const JobsApiException(403, 'forbidden'));
      expect(find.text('Не удалось выполнить действие. Попробуйте ещё раз.'), findsOneWidget);
      expectNoRawError();
    });

    testWidgets('404 with the job still listed reloads and says the status changed', (t) async {
      await openJob(t, const JobsApiException(404, 'not_found'));
      expect(find.text('Статус заказа уже изменился. Мы обновили данные.'), findsOneWidget);
    });

    testWidgets('404 with the job gone leaves the screen instead of a dead page', (t) async {
      await openJob(t, const JobsApiException(404, 'not_found'), keepJob: false);
      expect(find.byType(JobScreen), findsNothing);
    });

    testWidgets('offline action shows a message, not a raw exception', (t) async {
      await openJob(t, ScriptedApi.offline);
      expect(find.byKey(const Key('job-message')), findsOneWidget);
      expectNoRawError();
    });

    testWidgets('estimates/photos load failure on job details stays quiet and the page is usable', (t) async {
      final api = ScriptedApi([job(JobStatus.arrived)]);
      api.fail['estimates'] = ScriptedApi.server;
      api.fail['photos'] = ScriptedApi.offline;
      await pumpApp(t, JobScreen(job: job(JobStatus.arrived), api: api));
      await settle(t);
      expect(find.byType(JobScreen), findsOneWidget);
      expectNoRawError();
    });
  });

  group('state coverage: photos section', () {
    Widget section(ScriptedApi api) => ListView(children: [
          PhotosSection(jobId: 'j', status: JobStatus.arrived, api: api, picker: _NoPicker(), uploader: _NoUploader(), fixedKind: PhotoKind.before),
        ]);

    testWidgets('empty list is honest and a load failure offers a working retry', (t) async {
      final api = ScriptedApi();
      await pumpApp(t, section(api));
      await settle(t);
      expect(find.byKey(const Key('photos-reload')), findsNothing);
      api.fail['photos'] = ScriptedApi.offline;
      await pumpApp(t, section(api));
      await settle(t);
      expect(find.text('Не удалось загрузить список фото.'), findsOneWidget);
      expectNoRawError();
      api.fail.remove('photos');
      await t.tap(find.byKey(const Key('photos-reload')));
      await settle(t);
      expect(find.byKey(const Key('photos-reload')), findsNothing);
    });
  });
}
