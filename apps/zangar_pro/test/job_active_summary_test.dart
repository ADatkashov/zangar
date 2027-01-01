import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/job_active_summary.dart';
import 'package:zangar_pro/ui/job_screen.dart';
import 'package:zangar_pro/ui/pro_kit.dart';

import 'support/fake_jobs.dart';

void main() {
  Estimate estimate(String id, int amount, EstimateStatus status) =>
      Estimate(id: id, kind: EstimateKind.estimate, title: id, amountTenge: amount, status: status);

  Future<void> pump(WidgetTester t, JobStatus status, List<Estimate> estimates, {String? note, bool materials = false}) => t.pumpWidget(
    MaterialApp(
      theme: proLightTheme(),
      locale: const Locale('en'),
      supportedLocales: const [Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(
        body: SingleChildScrollView(
          child: JobActiveSummary(
            job: Job(id: 'j', status: status, serviceTitle: 'Fix tap', slot: DateTime(2026, 12, 14, 14), street: 'Abay 1', apartment: '', version: 1, note: note, materialsNeeded: materials),
            estimates: estimates,
            busy: false,
            onClient: () {},
            onCall: () async {},
            onDirections: () async {},
            onEstimate: (_) {},
          ),
        ),
      ),
    ),
  );

  testWidgets('working: the header totals approved estimates only, the row shows the waiting one', (t) async {
    await pump(t, JobStatus.inProgress, [
      estimate('a', 10000, EstimateStatus.approved),
      estimate('b', 5000, EstimateStatus.approved),
      estimate('c', 700, EstimateStatus.proposed),
      estimate('d', 99, EstimateStatus.withdrawn),
    ]);
    expect(t.widget<Text>(find.byKey(const Key('job-approved-total'))).data, ProKit.money(15000));
    expect(find.textContaining(ProKit.money(700)), findsOneWidget);
  });

  testWidgets('no estimates: no total and no estimate row', (t) async {
    await pump(t, JobStatus.inProgress, const []);
    expect(find.byKey(const Key('job-approved-total')), findsNothing);
    expect(find.byKey(const Key('job-estimate-row')), findsNothing);
  });

  testWidgets('the job description is never shown as the materials', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: proLightTheme(),
        locale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: JobScreen(
          job: Job(id: 'j', status: JobStatus.enRoute, serviceTitle: 'Fix tap', slot: DateTime(2026, 12, 14, 14), street: 'Abay 1', apartment: '', version: 1, note: 'Replace the tap', materialsNeeded: true),
          api: FakeApi([]),
        ),
      ),
    );
    await t.pumpAndSettle();
    Finder inside(String key, Finder what) => find.descendant(of: find.byKey(Key(key)), matching: what);
    expect(inside('job-note', find.textContaining('Replace the tap')), findsOneWidget);
    expect(inside('job-materials', find.byIcon(Icons.layers_outlined)), findsOneWidget);
    expect(inside('job-materials', find.textContaining('Replace the tap')), findsNothing);
  });
}
