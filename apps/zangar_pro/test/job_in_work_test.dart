import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/jobs/jobs_api.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/shell/pro_shell.dart';
import 'package:zangar_pro/ui/job_screen.dart';
import 'package:zangar_pro/ui/pro_kit.dart';
import 'package:zangar_pro/ui/slide_action.dart';
import 'package:zangar_pro/shell/app_settings.dart';

import 'support/job_steps.dart';
import 'support/fake_jobs.dart';

/// Job details in work (V3.1 9625:87162) and «Stages and comment» (127:203280).
void main() {
  Estimate estimate(String id, int amount, EstimateStatus status) =>
      Estimate(id: id, kind: EstimateKind.estimate, title: id, amountTenge: amount, status: status);

  Job inWork({String? note, bool materials = false, JobStatus status = JobStatus.inProgress}) => Job(
    id: 'j',
    status: status,
    serviceTitle: 'Fix tap',
    slot: DateTime(2026, 12, 14, 14),
    slotEnd: DateTime(2026, 12, 14, 15),
    startedAt: DateTime(2026, 12, 14, 14, 12),
    street: 'Abay 1',
    apartment: '',
    version: 1,
    note: note,
    materialsNeeded: materials,
    orderNumber: 'Z-1',
    customerName: 'Aliya N.',
  );

  Future<FakeApi> open(WidgetTester t, {Job? job, FakeApi? api, String lang = 'en'}) async {
    t.view.physicalSize = const Size(390, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final server = api ?? FakeApi([]);
    server.jobs = [job ?? inWork()];
    await t.pumpWidget(
      MaterialApp(
        theme: proLightTheme(),
        locale: Locale(lang),
        supportedLocales: [Locale(lang)],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: JobScreen(job: server.jobs.single, api: server),
      ),
    );
    await t.pumpAndSettle();
    return server;
  }

  Finder inside(String key, Finder what) => find.descendant(of: find.byKey(Key(key)), matching: what);

  const three = [
    WorkStage(id: 's1', position: 1, title: 'Remove the old trap', status: StageStatus.done),
    WorkStage(id: 's2', position: 2, title: 'Fit the pipe', status: StageStatus.inProgress),
    WorkStage(id: 's3', position: 3, title: 'Check for leaks', status: StageStatus.pending),
  ];

  testWidgets('the frame order: one client card, the stage bar, one route button, three rows, the slide', (t) async {
    final api = FakeApi([])..report = const WorkReport(stages: three);
    await open(t, api: api);
    expect(find.text('Order №Z-1'), findsOneWidget);
    expect(find.text('14:00–15:00'), findsOneWidget);
    expect(find.byKey(const Key('job-customer-card')), findsOneWidget);
    expect(find.byKey(const Key('today-call')), findsOneWidget);
    expect(find.byKey(const Key('today-chat')), findsNothing, reason: 'no chat service: no dead button');
    expect(find.byKey(const Key('job-directions')), findsOneWidget);
    expect(find.byKey(const Key('job-reschedule-request')), findsNothing);
    expect(inside('job-stages', find.text('1 of 3 stages done')), findsOneWidget);
    final order = [
      find.byKey(const Key('job-customer-card')),
      find.byType(SlideAction),
    ];
    final tops = [
      for (final f in [
        find.byKey(const Key('job-customer-card')),
        find.text('Stage 4 of 5'),
        find.byKey(const Key('job-directions')),
        find.byKey(const Key('job-price')),
        find.byKey(const Key('job-photos-entry')),
        find.byKey(const Key('job-stages')),
        find.byKey(const Key('job-problem-report')),
        order.last,
      ])
        t.getTopLeft(f).dy,
    ];
    expect(tops, [...tops]..sort());
  });

  testWidgets('the price row totals approved estimates only; a waiting one comes first', (t) async {
    final api = FakeApi([])
      ..estimates_.addAll([
        estimate('a', 10000, EstimateStatus.approved),
        estimate('b', 5000, EstimateStatus.approved),
        estimate('d', 99, EstimateStatus.withdrawn),
      ]);
    await open(t, api: api);
    expect(inside('job-price', find.text('Approved: ${ProKit.money(15000)}')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    api.estimates_.add(estimate('c', 700, EstimateStatus.proposed));
    await open(t, api: api);
    expect(inside('job-price', find.textContaining(ProKit.money(700))), findsOneWidget);
  });

  testWidgets('no estimates: the row offers to send one, and opens the price screen', (t) async {
    await open(t);
    expect(inside('job-price', find.text('Send the customer an estimate')), findsOneWidget);
    await t.tap(find.byKey(const Key('job-price')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('propose-price')), findsOneWidget);
  });

  testWidgets('the job description is never shown as the materials', (t) async {
    for (final status in [JobStatus.enRoute, JobStatus.inProgress]) {
      await t.pumpWidget(const SizedBox());
      await open(t, job: inWork(status: status, note: 'Replace the tap', materials: true));
      expect(inside('job-note', find.textContaining('Replace the tap')), findsOneWidget);
      expect(inside('job-materials', find.byIcon(Icons.layers_outlined)), findsOneWidget);
      expect(inside('job-materials', find.textContaining('Replace the tap')), findsNothing);
    }
  });

  testWidgets('the slide alternative opens the completion review, which keeps the price gate', (t) async {
    final api = await open(t, api: FakeApi([])..paymentData = const OrderPayment());
    await t.tap(find.byKey(const Key('slide-alternative')));
    await t.pumpAndSettle();
    await t.tap(slideConfirm());
    await t.pumpAndSettle();
    expect(find.byKey(const Key('finish-blocked')), findsOneWidget);
    expect(api.calls.where((c) => c.startsWith('complete')), isEmpty);
  });

  Future<void> openStages(WidgetTester t) async {
    await t.tap(find.byKey(const Key('job-stages')));
    await t.pumpAndSettle();
  }

  testWidgets('stages: start, finish and add one; the row follows the server', (t) async {
    final api = FakeApi([])..report = const WorkReport(stages: three);
    await open(t, api: api);
    await openStages(t);
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('In progress · Mark as done'), findsOneWidget);
    expect(find.text('Waiting · Start'), findsOneWidget);
    await t.tap(find.byKey(const Key('stage-s3')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('stage-s2')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('stage-s1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('stage-add')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('stage-name')), '  Clean up ');
    await t.pump();
    await t.tap(find.byKey(const Key('stage-add-confirm')));
    await t.pumpAndSettle();
    expect(api.calls, ['stage:j:s3:in_progress', 'stage:j:s2:done', 'stage-add:j:Clean up']);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(inside('job-stages', find.text('2 of 4 stages done')), findsOneWidget);
  });

  testWidgets('a refused stage is retried under the same key', (t) async {
    final api = FakeApi([])..reportWriteError = const JobsApiException(0, 'offline');
    await open(t, api: api);
    await openStages(t);
    for (var i = 0; i < 2; i++) {
      await t.tap(find.byKey(const Key('stage-add')));
      await t.pumpAndSettle();
      if (i == 0) await t.enterText(find.byKey(const Key('stage-name')), 'Clean up');
      await t.pump();
      await t.tap(find.byKey(const Key('stage-add-confirm')));
      await t.pumpAndSettle();
      expect(find.text('Could not save. Try again'), findsOneWidget);
    }
    expect(api.stageKeys, hasLength(2));
    expect(api.stageKeys.toSet(), hasLength(1));
  });

  testWidgets('the comment is saved; an empty or unchanged one is not sent', (t) async {
    final api = FakeApi([]);
    await open(t, api: api);
    await openStages(t);
    FilledButton save() => t.widget(inside('master-comment-save', find.byType(FilledButton)));
    expect(save().onPressed, isNull);
    await t.enterText(find.byKey(const Key('master-comment')), ' Replaced the trap ');
    await t.pump();
    await t.tap(find.byKey(const Key('master-comment-save')));
    await t.pumpAndSettle();
    expect(api.calls, ['comment:j:Replaced the trap']);
    expect(find.text('Comment saved'), findsOneWidget);
    expect(save().onPressed, isNull);
    await t.enterText(find.byKey(const Key('master-comment')), '');
    await t.pump();
    expect(save().onPressed, isNull);
  });

  testWidgets('leaving with an unsaved comment asks first', (t) async {
    await open(t);
    await openStages(t);
    await t.enterText(find.byKey(const Key('master-comment')), 'Draft');
    await t.pump();
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('discard-dialog')), findsOneWidget);
  });

  testWidgets('the server closes the order: the screen stops offering writes', (t) async {
    final api = FakeApi([])
      ..report = const WorkReport(stages: three)
      ..reportWriteError = const JobsApiException(409, 'invalid_state');
    await open(t, api: api);
    await openStages(t);
    await t.tap(find.byKey(const Key('stage-s3')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('stages-message')), findsOneWidget);
    expect(find.byKey(const Key('stage-add')), findsNothing);
    expect(find.byKey(const Key('master-comment-save')), findsNothing);
    expect(find.text('Waiting'), findsOneWidget);
  });

  testWidgets('a report that cannot be read says so and can be retried', (t) async {
    final api = FakeApi([])..reportError = const JobsApiException(500, 'http_500');
    await open(t, api: api);
    expect(inside('job-stages', find.text('Could not load the stages')), findsOneWidget);
    await openStages(t);
    api.reportError = null;
    await t.tap(find.byKey(const Key('stages-retry')));
    await t.pumpAndSettle();
    expect(find.text('No stages added yet'), findsOneWidget);
  });

  testWidgets('a completed job reads its stages and comment; with nothing written there is no row', (t) async {
    await open(t, job: inWork(status: JobStatus.completed));
    expect(find.byKey(const Key('job-stages')), findsNothing);
    await t.pumpWidget(const SizedBox());
    final api = FakeApi([])..report = const WorkReport(stages: three, comment: 'All dry');
    await open(t, api: api, job: inWork(status: JobStatus.completed));
    expect(inside('job-stages', find.text('3 stages')), findsOneWidget);
    await openStages(t);
    expect(find.byKey(const Key('master-comment-text')), findsOneWidget);
    expect(find.byKey(const Key('stage-add')), findsNothing);
    expect(find.byKey(const Key('master-comment-save')), findsNothing);
    await t.tap(find.byKey(const Key('stage-s3')));
    await t.pumpAndSettle();
    expect(api.calls, isEmpty);
  });

  testWidgets('RU and KK rows are in the language of the app', (t) async {
    for (final (lang, text) in [('ru', '1 из 3 этапов готово'), ('kk', 'Дайын кезеңдер: 1 / 3')]) {
      await t.pumpWidget(const SizedBox());
      await open(t, api: FakeApi([])..report = const WorkReport(stages: three), lang: lang);
      expect(inside('job-stages', find.text(text)), findsOneWidget);
    }
  });

  testWidgets('Today shows the same rows for the job in work', (t) async {
    t.view.physicalSize = const Size(390, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = FakeApi([job(JobStatus.inProgress, id: 'p1', slot: CityTime.now())])..report = const WorkReport(stages: three);
    await t.pumpWidget(
      MaterialApp(
        theme: proLightTheme(),
        locale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ProShell(api: api, settings: AppSettings(), onSignOut: () {}),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('today-price')), findsOneWidget);
    expect(find.byKey(const Key('today-work-photos')), findsOneWidget);
    expect(inside('job-stages', find.text('1 of 3 stages done')), findsOneWidget);
    await t.tap(find.byKey(const Key('job-stages')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('stage-s2')));
    await t.pumpAndSettle();
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(inside('job-stages', find.text('2 of 3 stages done')), findsOneWidget);
  });
}
