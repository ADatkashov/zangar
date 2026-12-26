import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/job_screen.dart';
import 'package:zangar_pro/ui/estimate_editor_screen.dart';
import 'package:zangar_pro/ui/estimate_detail_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'pushed.dart';
import 'shot.dart';

import 'capture_fixtures.dart';

void registerJobsCaptures() {
  testWidgets('capture estimate detail 43 44 45', skip: !shotsEnabled, (
    t,
  ) async {
    Estimate est(EstimateStatus st) => Estimate(
      id: 'e1',
      kind: EstimateKind.estimate,
      title: 'Замена и подключение смесителя',
      amountTenge: 36200,
      status: st,
      lines: const [
        EstimateLine(kind: EstimateLineKind.service, title: 'Замена смесителя', qty: 1, unit: 'усл.', unitPriceTenge: 8000),
        EstimateLine(kind: EstimateLineKind.service, title: 'Демонтаж старого смесителя', qty: 1, unit: 'усл.', unitPriceTenge: 3000),
        EstimateLine(kind: EstimateLineKind.material, title: 'Смеситель (кухонный)', qty: 1, unit: 'шт.', unitPriceTenge: 24000),
        EstimateLine(kind: EstimateLineKind.material, title: 'Уплотнительная лента', qty: 1, unit: 'шт.', unitPriceTenge: 1200),
      ],
    );
    final j = Job(
      id: 'a',
      status: JobStatus.accepted,
      serviceTitle: 'Ремонт смесителя на кухне',
      slot: DateTime(2026, 1, 30, 14),
      slotEnd: DateTime(2026, 1, 30, 17),
      street: 'Алматы, ул. Сатпаева, 90',
      apartment: 'кв. 45',
      version: 1,
      customerName: 'Алибек С.',
      orderNumber: 'ZP-01458',
    );
    // Logical size = the reference JPEG's own aspect ratio.
    for (final (name, st, width, height) in [
      ('pro43d', EstimateStatus.proposed, 512.0, 768.0),
      ('pro44d', EstimateStatus.approved, 450.0, 800.0),
      ('pro45d', EstimateStatus.rejected, 400.0, 800.0),
    ]) {
      await captureScreen(
        t,
        name,
        Pushed(EstimateDetailScreen(estimate: est(st), job: j, onWithdraw: () async {}, onRevise: () {})),
        logical: Size(width, height),
      );
    }
  });

  testWidgets('capture estimate 320 dark', skip: !shotsEnabled, (t) async {
    final api = tripApi();
    final job = Job(
      id: 'a',
      status: JobStatus.accepted,
      serviceTitle: 'Ремонт смесителя на кухне',
      slot: DateTime(2026, 1, 30, 14),
      slotEnd: DateTime(2026, 1, 30, 17),
      street: 'Алматы, ул. Сатпаева, 90',
      apartment: 'кв. 45',
      version: 1,
      orderNumber: 'ZP-01458',
      customerName: 'Айгерім Н.',
    );
    const est = Estimate(
      id: 'e1',
      kind: EstimateKind.estimate,
      title: 'Замена и подключение смесителя',
      amountTenge: 36200,
      status: EstimateStatus.rejected,
      lines: [
        EstimateLine(kind: EstimateLineKind.service, title: 'Демонтаж старого смесителя', qty: 1, unit: 'усл.', unitPriceTenge: 3000),
        EstimateLine(kind: EstimateLineKind.material, title: 'Смеситель (кухонный)', qty: 1, unit: 'шт.', unitPriceTenge: 24000),
      ],
    );
    for (final (suffix, size, mode) in [
      ('_320', const Size(320, 640), ThemeMode.light),
      ('_dark', const Size(412, 800), ThemeMode.dark),
    ]) {
      await captureScreen(
        t,
        'pro38$suffix',
        Pushed(EstimateEditorScreen(api: api, jobId: 'a', initialTitle: 'Ремонт смесителя на кухне', orderNumber: 'ZP-01458')),
        logical: size,
        mode: mode,
        settle: (t) async {
          await t.pumpAndSettle();
          await addEstimateLine(t, 'line-kind-material', 'Смеситель кухонный', '35000');
          FocusManager.instance.primaryFocus?.unfocus();
          await t.pumpAndSettle();
        },
      );
      await captureScreen(
        t,
        'pro45d$suffix',
        Pushed(EstimateDetailScreen(estimate: est, job: job, onRevise: () {})),
        logical: size,
        mode: mode,
      );
    }
  });

  testWidgets('capture job screens', skip: !shotsEnabled, (t) async {
    final api = tripApi();
    Job rich(JobStatus st, {String? cancelReasonCategory}) => Job(
      id: 'r',
      status: st,
      serviceTitle: 'Установка смесителя',
      slot: DateTime(2026, 12, 14, 14),
      slotEnd: DateTime(2026, 12, 14, 16),
      startedAt: CityTime.now().subtract(
        const Duration(minutes: 12, seconds: 34),
      ),
      acceptedAt: DateTime(2026, 12, 14, 10, 24),
      enRouteAt: DateTime(2026, 12, 14, 11, 10),
      arrivedAt: DateTime(2026, 12, 14, 11, 32),
      street: 'Алматы, ул. Абая, 150',
      apartment: 'кв. 45',
      note: 'Демонтаж старого смесителя, установка нового смесителя, проверка герметичности.',
      version: 1,
      orderNumber: '4587',
      customerName: 'Айнур М.',
      materialsNeeded: true,
      latitude: 43.24,
      longitude: 76.89,
      cancelReasonCategory: cancelReasonCategory,
    );
    await trio(
      t,
      'pro24',
      () => JobScreen(job: rich(JobStatus.accepted), api: api),
    );
    await trio(
      t,
      'pro21',
      () => JobScreen(job: rich(JobStatus.assigned), api: api),
    );
    await trio(
      t,
      'pro29',
      () => JobScreen(job: rich(JobStatus.enRoute), api: api),
    );
    await trio(
      t,
      'pro31',
      () => JobScreen(job: rich(JobStatus.arrived), api: api),
    );
    // Ref 33 shows an approved estimate: the header total and the details row.
    final api33 = tripApi()
      ..estimates_.add(
        const Estimate(id: 'e33', kind: EstimateKind.estimate, title: 'Замена смесителя', amountTenge: 15000, status: EstimateStatus.approved),
      );
    await trio(
      t,
      'pro33',
      () => JobScreen(job: rich(JobStatus.inProgress), api: api33),
    );
    await trio(
      t,
      'pro25',
      () => JobScreen(
        job: rich(JobStatus.cancelled, cancelReasonCategory: 'changed_plans'),
        api: api,
      ),
    );
    await api.propose(
      'r',
      kind: EstimateKind.estimate,
      title: 'Замена и подключение смесителя',
      amountTenge: 39400,
      lines: const [
        EstimateLine(
          kind: EstimateLineKind.service,
          title: 'Замена смесителя',
          qty: 1,
          unit: 'услуга',
          unitPriceTenge: 12000,
        ),
        EstimateLine(
          kind: EstimateLineKind.material,
          title: 'Смеситель для кухни',
          qty: 1,
          unit: 'шт',
          unitPriceTenge: 24900,
        ),
        EstimateLine(
          kind: EstimateLineKind.material,
          title: 'Расходные материалы',
          qty: 1,
          unit: 'компл.',
          unitPriceTenge: 2500,
        ),
      ],
    );
    await captureScreen(
      t,
      'pro43',
      JobScreen(job: rich(JobStatus.arrived), api: api),
      settle: (t) async {
        await t.pumpAndSettle();
        for (var i = 0; i < 12; i++) {
          final f = find.byKey(const Key('estimate-banner-e1'));
          if (f.evaluate().isNotEmpty) {
            final dy = t.getCenter(f).dy;
            if (dy >= 0 && dy < 500) break;
          }
          await t.drag(find.byType(ListView).first, const Offset(0, -250));
          await t.pumpAndSettle();
        }
      },
    );
    Future<void> toBanner(String key) async {
      await t.pumpAndSettle();
      for (var i = 0; i < 12; i++) {
        final f = find.byKey(Key(key));
        if (f.evaluate().isNotEmpty) {
          final dy = t.getCenter(f).dy;
          if (dy >= 0 && dy < 500) break;
        }
        await t.drag(find.byType(ListView).first, const Offset(0, -250));
        await t.pumpAndSettle();
      }
    }

    final api44 = tripApi();
    api44.estimates_.add(
      const Estimate(
        id: 'e44',
        kind: EstimateKind.estimate,
        title: 'Замена и подключение смесителя',
        amountTenge: 36200,
        status: EstimateStatus.approved,
        lines: [
          EstimateLine(
            kind: EstimateLineKind.service,
            title: 'Замена смесителя',
            qty: 1,
            unit: 'услуга',
            unitPriceTenge: 8000,
          ),
          EstimateLine(
            kind: EstimateLineKind.service,
            title: 'Демонтаж старого смесителя',
            qty: 1,
            unit: 'услуга',
            unitPriceTenge: 3000,
          ),
          EstimateLine(
            kind: EstimateLineKind.material,
            title: 'Смеситель (кухонный)',
            qty: 1,
            unit: 'шт',
            unitPriceTenge: 24000,
          ),
          EstimateLine(
            kind: EstimateLineKind.material,
            title: 'Уплотнительная лента',
            qty: 1,
            unit: 'шт',
            unitPriceTenge: 1200,
          ),
        ],
      ),
    );
    await captureScreen(
      t,
      'pro44',
      JobScreen(job: rich(JobStatus.arrived), api: api44),
      settle: (_) => toBanner('estimate-banner-e44'),
      logical: const Size(450, 800),
    );
    final api45 = tripApi();
    api45.estimates_.add(
      const Estimate(
        id: 'e45',
        kind: EstimateKind.estimate,
        title: 'Замена и подключение смесителя',
        amountTenge: 45800,
        status: EstimateStatus.rejected,
        lines: [
          EstimateLine(
            kind: EstimateLineKind.service,
            title: 'Установка смесителя',
            qty: 1,
            unit: 'шт',
            unitPriceTenge: 8000,
          ),
          EstimateLine(
            kind: EstimateLineKind.material,
            title: 'Смеситель (стандарт)',
            qty: 1,
            unit: 'шт',
            unitPriceTenge: 28000,
          ),
        ],
      ),
    );
    await captureScreen(
      t,
      'pro45',
      JobScreen(job: rich(JobStatus.arrived), api: api45),
      settle: (_) => toBanner('estimate-banner-e45'),
      logical: const Size(400, 800),
    );
    Future<void> openFromJob(String triggerKey) async {
      await t.pumpAndSettle();
      for (var i = 0; i < 10; i++) {
        if (find.byKey(Key(triggerKey)).evaluate().isNotEmpty) break;
        await t.drag(find.byType(ListView).first, const Offset(0, -250));
        await t.pumpAndSettle();
      }
      await t.ensureVisible(find.byKey(Key(triggerKey)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key(triggerKey)));
      await t.pumpAndSettle();
    }

    await captureScreen(
      t,
      'pro35',
      JobScreen(job: rich(JobStatus.arrived), api: tripApi()),
      settle: (_) => openFromJob('job-problem-report'),
    );
    await captureScreen(
      t,
      'pro36',
      JobScreen(job: rich(JobStatus.accepted), api: tripApi()),
      settle: (_) => openFromJob('job-reschedule-request'),
    );
    await captureScreen(
      t,
      'pro38',
      Pushed(
        EstimateEditorScreen(
          api: api,
          jobId: 'a',
          initialTitle: 'Ремонт смесителя на кухне',
          orderNumber: 'ZP-01458',
        ),
      ),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.enterText(
          find.byKey(const Key('est-note')),
          'Демонтаж старого смесителя, установка нового, подключение и проверка на протечки.',
        );
        await addEstimateLine(t, 'line-kind-material', 'Смеситель кухонный', '35000');
        await addEstimateLine(t, 'line-kind-service', 'Установка смесителя', '12000');
        FocusManager.instance.primaryFocus?.unfocus();
        t.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture filter and client 20 34', skip: !shotsEnabled, (
    t,
  ) async {
    final api = tripApi();
    await captureScreen(
      t,
      'pro20',
      shell(api),
      settle: (t) async {
        await t.pumpAndSettle();
        await tab(t, 'tab-orders');
        await t.tap(find.byKey(const Key('jobs-filter')));
        await t.pumpAndSettle();
      },
    );
    final clientJob = Job(
      id: 'r',
      status: JobStatus.accepted,
      serviceTitle: 'Установка смесителя',
      slot: DateTime(2026, 12, 14, 14),
      slotEnd: DateTime(2026, 12, 14, 16),
      startedAt: CityTime.now().subtract(
        const Duration(minutes: 12, seconds: 34),
      ),
      acceptedAt: DateTime(2026, 12, 14, 10, 24),
      enRouteAt: DateTime(2026, 12, 14, 11, 10),
      arrivedAt: DateTime(2026, 12, 14, 11, 32),
      street: 'Алматы, ул. Абая, 150',
      apartment: 'кв. 45',
      note: 'Демонтаж старого смесителя, установка нового смесителя, проверка герметичности.',
      version: 1,
      orderNumber: '4587',
      customerName: 'Айнур М.',
      materialsNeeded: true,
      latitude: 43.24,
      longitude: 76.89,
    );
    await captureScreen(
      t,
      'pro34',
      JobScreen(job: clientJob, api: api),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('job-customer-card')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture confirm screens 22 28 30 32', skip: !shotsEnabled, (
    t,
  ) async {
    Job rich(JobStatus st) => Job(
      id: 'r',
      status: st,
      serviceTitle: 'Установка смесителя',
      slot: DateTime(2026, 12, 14, 14),
      slotEnd: DateTime(2026, 12, 14, 16),
      startedAt: CityTime.now().subtract(
        const Duration(minutes: 12, seconds: 34),
      ),
      acceptedAt: DateTime(2026, 12, 14, 10, 24),
      enRouteAt: DateTime(2026, 12, 14, 11, 10),
      arrivedAt: DateTime(2026, 12, 14, 11, 32),
      street: 'Алматы, ул. Абая, 150',
      apartment: 'кв. 45',
      note: 'Демонтаж старого смесителя, установка нового смесителя, проверка герметичности.',
      version: 1,
      orderNumber: '4587',
      customerName: 'Айнур М.',
      materialsNeeded: true,
      latitude: 43.24,
      longitude: 76.89,
    );
    Future<void> openAction(String triggerKey) async {
      await t.pumpAndSettle();
      for (var i = 0; i < 10; i++) {
        if (find.byKey(Key(triggerKey)).evaluate().isNotEmpty) break;
        await t.drag(find.byType(ListView).first, const Offset(0, -250));
        await t.pumpAndSettle();
      }
      await t.ensureVisible(find.byKey(Key(triggerKey)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key(triggerKey)));
      await t.pumpAndSettle();
    }

    await captureScreen(
      t,
      'pro22',
      JobScreen(job: rich(JobStatus.assigned), api: tripApi()),
      settle: (_) => openAction('action-accept'),
    );
    await captureScreen(
      t,
      'pro28',
      JobScreen(job: rich(JobStatus.accepted), api: tripApi()),
      settle: (_) => openAction('action-depart'),
    );
    await captureScreen(
      t,
      'pro30',
      JobScreen(job: rich(JobStatus.enRoute), api: tripApi()),
      settle: (_) => openAction('action-arrive'),
    );
    await captureScreen(
      t,
      'pro32',
      JobScreen(job: rich(JobStatus.arrived), api: tripApi()),
      settle: (_) => openAction('action-start'),
    );
    await captureScreen(
      t,
      'pro23',
      JobScreen(job: rich(JobStatus.assigned), api: tripApi()),
      settle: (_) => openAction('action-decline'),
    );
    // Round 3: the changed screens again at 320 dp and in dark mode.
    for (final (suffix, size, mode) in [
      ('_320', const Size(320, 640), ThemeMode.light),
      ('_dark', const Size(412, 800), ThemeMode.dark),
    ]) {
      for (final (name, status, trigger) in [
        ('pro23', JobStatus.assigned, 'action-decline'),
        ('pro28', JobStatus.accepted, 'action-depart'),
        ('pro30', JobStatus.enRoute, 'action-arrive'),
      ]) {
        await captureScreen(
          t,
          '$name$suffix',
          JobScreen(job: rich(status), api: tripApi()),
          logical: size,
          mode: mode,
          settle: (_) => openAction(trigger),
        );
      }
    }
  });
}
