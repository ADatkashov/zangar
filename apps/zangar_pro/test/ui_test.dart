import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/dashboard_screen.dart';
import 'package:zangar_pro/ui/jobs_screen.dart';

import 'support/job_steps.dart';
import 'support/fake_jobs.dart';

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
    theme: proLightTheme(),
    darkTheme: proDarkTheme(),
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
      // The V3.1 card: «day · number · address» under the service, the time of an open job or the date of a finished one.
      expect(find.textContaining('№Z-10458 · Абая 10, 25'), findsOneWidget);
      expect(find.text('Новый заказ'), findsOneWidget);
      expect(find.text('Выполнен'), findsOneWidget);
      final newY = t.getTopLeft(find.byKey(const Key('job-new'))).dy;
      final doneY = t.getTopLeft(find.byKey(const Key('job-done'))).dy;
      expect(newY, lessThan(doneY));
      expect(find.textContaining('9 дек'), findsOneWidget);
      expect(find.text('7 дек'), findsOneWidget);
      expect(find.text('09:00'), findsOneWidget);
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

  testWidgets('«check again» on the waiting dashboard accepts the company invite then loads the profile', (t) async {
    final api = FakeApi([])
      ..meError = const JobsApiException(403, 'not_a_specialist')
      ..acceptClearsError = true;
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: proLightTheme(),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: DashboardScreen(key: ObjectKey(api), api: api),
    ));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('account-waiting')), findsOneWidget);
    expect(find.text('Принять приглашение компании'), findsNothing);
    await t.ensureVisible(find.text('Проверить снова'));
    await t.pumpAndSettle();
    await t.tap(find.text('Проверить снова'));
    await t.pumpAndSettle();
    expect(api.acceptInviteCalled, isTrue);
    expect(api.calls, contains('acceptInvite'));
    expect(find.byKey(const Key('account-waiting')), findsNothing);
    // Ref 6: the just-linked success screen appears once, then continues to the dashboard.
    expect(find.byKey(const Key('linked-success')), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('linked-continue')));
    await t.pumpAndSettle();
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
    expect(find.byKey(const Key('job-back-to-orders')), findsOneWidget);
    expect(find.textContaining('Изменились планы'), findsWidgets);
  });

  testWidgets('a cancelled job keeps earlier photos viewable and offers no upload', (t) async {
    final api = FakeApi([job(JobStatus.cancelled, id: 'jc3')])
      ..photos_.add(const JobPhoto(id: 'p1', kind: PhotoKind.before, status: PhotoStatus.uploaded, sizeBytes: 1));
    await pump(t, api);
    await t.tap(find.byKey(const Key('job-jc3')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('job-photos-entry')), findsOneWidget);
    expect(find.byKey(const Key('photo-camera')), findsNothing);
  });

  testWidgets(
    'walks the whole job: accept, depart, arrive, start, complete; every step is a server call',
    (t) async {
      // A fixed-price order: the server has an agreed amount, so no estimate is needed.
      final api = FakeApi([job(JobStatus.assigned)])..paymentData = const OrderPayment(amountTenge: 9000);
      await pump(t, api);
      await t.tap(find.byKey(const Key('job-j1')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('job-address')), findsOneWidget);
      expect(find.text('Абая 10, 25'), findsOneWidget);
      for (final (key, label) in [
        ('action-accept', 'Принят'),
        ('action-depart', 'В пути'),
        ('action-arrive', 'На месте'),
        ('action-start', 'В работе'),
      ]) {
        // Every step after accepting is slid; its tap alternative confirms in a dialog.
        final slid = key != 'action-accept';
        await t.tap(find.byKey(Key(slid ? 'slide-alternative' : key)));
        await t.pumpAndSettle();
        // Accept is one press, as on «Today»; the later steps still ask.
        if (key != 'action-accept') {
          final confirm = slid ? slideConfirm() : find.byKey(const Key('action-confirm'));
          expect(confirm, findsOneWidget, reason: 'confirmation for $key');
          await t.tap(confirm);
          await t.pumpAndSettle();
        }
        // The status pill of the V2 summary names the state.
        final pill = find.descendant(of: find.byKey(const Key('job-status')), matching: find.byType(Text));
        expect(t.widget<Text>(pill).data, label);
      }
      await openCompletion(t);
      await t.tap(find.byKey(const Key('slide-alternative')));
      await t.pumpAndSettle();
      await t.tap(slideConfirm());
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
    await t.pump();
    await t.tap(find.byKey(const Key('action-accept')), warnIfMissed: false);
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
      expect(find.text('Причина отказа'), findsOneWidget);
      await t.tap(find.byKey(const Key('decline-back')));
      await t.pumpAndSettle();
      expect(api.calls, isEmpty);
      await t.tap(find.byKey(const Key('action-decline')));
      await t.pumpAndSettle();
      expect(
        t.widget<FilledButton>(find.byKey(const Key('decline-confirm'))).onPressed,
        isNull,
      ); // a reason is required (ref 23)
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
        await t.scrollUntilVisible(find.byKey(const Key('slide-action')), 200, scrollable: find.byType(Scrollable).last);
        expect(t.takeException(), isNull, reason: lang);
        expect(find.byKey(const Key('slide-action')), findsOneWidget);
      }
    },
  );

  testWidgets('after an approved price the next proposal is extra work, with no switch and no description', (t) async {
    final api = FakeApi([job(JobStatus.arrived)])
      ..estimates_.add(const Estimate(id: 'e0', kind: EstimateKind.estimate, title: 'Цена', amountTenge: 5000, status: EstimateStatus.approved));
    await pump(t, api);
    await t.tap(find.byKey(const Key('job-j1')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('propose-price')), 120);
    await Scrollable.ensureVisible(t.element(find.byKey(const Key('propose-price'))), alignment: 0.25);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('propose-price')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('est-note')), findsNothing);
    await t.tap(find.byKey(const Key('est-add-line')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('line-title')), 'Замена сифона');
    await t.enterText(find.byKey(const Key('line-price')), '4000');
    await t.tap(find.byKey(const Key('line-save')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('est-send')));
    await t.pumpAndSettle();
    expect(api.estimates_.last.kind, EstimateKind.extra);
  });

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
      await t.tap(find.byKey(const Key('est-preview')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('est-preview-send')), findsOneWidget); // preview before sending
      await t.tap(find.byKey(const Key('est-preview-send')));
      await t.pumpAndSettle();
      expect(api.calls, ['propose:Замена розетки:12000']);
      expect(api.estimates_.single.kind, EstimateKind.estimate);
      expect(find.text('Ждёт решения клиента'), findsOneWidget);
      expect(find.text('Ожидаем ответ клиента'), findsOneWidget);
      expect(
        find.byKey(const Key('propose-price')),
        findsNothing,
      ); // one open proposal at a time

      await t.tap(find.byKey(const Key('slide-alternative')));
      await t.pumpAndSettle();
      await t.tap(slideConfirm());
      await t.pumpAndSettle();
      Future<void> tapKey(String key) async {
        await t.ensureVisible(find.byKey(Key(key)));
        await t.pumpAndSettle();
        await t.tap(find.byKey(Key(key)));
        await t.pumpAndSettle();
      }

      // Waiting for the answer: the reason is shown and nothing can be completed.
      await openCompletion(t);
      expect(find.text('Клиент ещё не ответил по цене'), findsOneWidget);
      await t.drag(find.byKey(const Key('slide-action')), const Offset(600, 0));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('slide-alternative')), findsNothing);
      expect(api.calls.where((c) => c.startsWith('complete')), isEmpty);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();

      await openPrice(t);
      await tapKey('withdraw-e1');
      await tapKey('withdraw-confirm');
      await t.scrollUntilVisible(find.text('Отозвано'), -100);
      expect(find.text('Отозвано'), findsOneWidget);
      await t.scrollUntilVisible(find.byKey(const Key('propose-price')), 100);
      expect(find.byKey(const Key('propose-price')), findsOneWidget);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();

      // Withdrawn leaves no agreed price: still blocked, with the way out on the screen.
      await openCompletion(t);
      expect(find.text('Смета не отправлена'), findsOneWidget);
      await tapKey('finish-propose');
      await t.enterText(find.byKey(const Key('est-title')), 'Замена розетки');
      await tapKey('est-add-line');
      await t.enterText(find.byKey(const Key('line-title')), 'Замена розетки');
      await t.enterText(find.byKey(const Key('line-price')), '9000');
      await tapKey('line-save');
      await tapKey('est-send'); // sends straight from the editor
      expect(api.calls.last, 'propose:Замена розетки:9000');
      expect(find.text('Клиент ещё не ответил по цене'), findsOneWidget);

      // The customer approves: the review opens and completion goes through.
      final sent = api.estimates_.last;
      api.estimates_[api.estimates_.length - 1] = Estimate(
        id: sent.id,
        kind: sent.kind,
        title: sent.title,
        amountTenge: sent.amountTenge,
        status: EstimateStatus.approved,
        lines: sent.lines,
      );
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      await openCompletion(t);
      await tapKey('slide-alternative');
      await t.tap(slideConfirm());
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
      await openPrice(t);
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
      expect(find.byKey(const Key('est-error')), findsOneWidget); // a direct send reports it in the editor
      await t.tap(find.byKey(const Key('est-preview')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('est-preview-send')), findsOneWidget);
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
