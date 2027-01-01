import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/jobs/photo_io.dart';
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/pro_shell.dart';
import 'package:zangar_pro/ui/job_screen.dart';

import 'photos_test.dart' show FakePicker, FakeUploader, png;
import 'support/job_steps.dart';
import 'support/fake_jobs.dart' show FakeApi, job;

/// Nested-screen Back suite (NAVIGATION_MAP open items): Schedule scroll restore, the job-call dialog,
/// photo preview, estimate preview and the completion screens. System Back goes through `handlePopRoute`.
class _Stack extends NavigatorObserver {
  final routes = <Route<dynamic>>[];
  int get depth => routes.length;
  @override
  void didPush(Route<dynamic> r, Route<dynamic>? p) => routes.add(r);
  @override
  void didPop(Route<dynamic> r, Route<dynamic>? p) => routes.remove(r);
  @override
  void didRemove(Route<dynamic> r, Route<dynamic>? p) => routes.remove(r);
}

class _Env {
  _Env(this.t) : nav = _Stack();
  final WidgetTester t;
  final _Stack nav;
  int exits = 0;

  Future<void> pump(Widget home) async {
    t.view.physicalSize = const Size(800, 1600);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.pop') exits++;
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await t.pumpWidget(
      MaterialApp(
        navigatorObservers: [nav],
        theme: proLightTheme(),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: home,
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> back() async {
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
  }

  Future<void> tap(String key) async {
    final f = find.byKey(Key(key));
    if (f.evaluate().isEmpty) {
      await t.scrollUntilVisible(f, 200, scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical).last);
    }
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  bool has(String key) => find.byKey(Key(key)).evaluate().isNotEmpty;
}

/// A root page that pushes [JobScreen], so Back from the job has somewhere to land.
Widget _jobHost(FakeApi api, Job j, {FakePicker? picker}) => Builder(
  builder: (c) => Scaffold(
    body: Center(
      child: TextButton(
        key: const Key('host-open'),
        onPressed: () => Navigator.of(c).push(
          MaterialPageRoute<void>(builder: (_) => JobScreen(job: j, api: api, picker: picker ?? FakePicker(null), uploader: FakeUploader())),
        ),
        child: const Text('open'),
      ),
    ),
  ),
);

Future<_Env> _openJob(WidgetTester t, FakeApi api, Job j, {FakePicker? picker}) async {
  final e = _Env(t);
  await e.pump(_jobHost(api, j, picker: picker));
  await e.tap('host-open');
  return e;
}

/// The camera of the «before work» section: its «Take» tile, then the sheet's first button.
Future<void> _camera(WidgetTester t, dynamic e) async {
  await t.tap(find.byKey(const Key('photo-add-tile')).first);
  await t.pumpAndSettle();
  await e.tap('photo-camera');
}

void main() {
  testWidgets('Schedule tab: scroll offset survives a trip to another tab', (t) async {
    final e = _Env(t);
    await e.pump(ProShell(api: FakeApi([]), settings: AppSettings(), onSignOut: () {}));
    t.view.physicalSize = const Size(800, 700); // short viewport: the schedule must scroll
    await t.pumpAndSettle();
    await e.tap('tab-schedule');
    final list = find.descendant(of: find.byKey(const Key('tab-body-schedule')), matching: find.byType(Scrollable)).first;
    double offset() => t.state<ScrollableState>(list).position.pixels;
    await t.drag(list, const Offset(0, -300));
    await t.pumpAndSettle();
    final before = offset();
    expect(before, greaterThan(0), reason: 'the schedule is taller than the viewport');
    await e.tap('tab-orders');
    expect(e.has('tab-body-schedule'), false, reason: 'only the selected tab is built');
    await e.tap('tab-schedule');
    expect(offset(), closeTo(before, 40), reason: 'Schedule scroll restored from PageStorage');
    await e.back(); // Schedule -> Home, never exits
    expect(e.exits, 0);
    expect(e.has('tab-body-schedule'), false);
  });

  testWidgets('job-call dialog: Back closes only the dialog; the job stays and the app stays open', (t) async {
    final api = FakeApi([job(JobStatus.inProgress, id: 'p1', customerName: 'Айнур')]);
    final e = await _openJob(t, api, api.jobs.first);
    final depth = e.nav.depth;
    await e.tap('today-call');
    expect(e.has('job-call-dialog'), true);
    expect(e.nav.depth, depth + 1, reason: 'the dialog is one route');
    expect(find.textContaining('Айнур'), findsWidgets);
    await e.back();
    expect(e.has('job-call-dialog'), false);
    expect(e.nav.depth, depth, reason: 'the job screen stays');
    expect(e.has('today-call'), true);
    await e.tap('today-call'); // reopening does not stack a second dialog
    expect(find.byKey(const Key('job-call-dialog')), findsOneWidget);
    await t.tap(find.text('Закрыть'));
    await t.pumpAndSettle();
    expect(e.has('job-call-dialog'), false);
    await e.back();
    expect(e.nav.depth, depth - 1, reason: 'Back then leaves the job once');
    expect(e.exits, 0);
  });

  testWidgets('photo preview: Back returns to the job without uploading; discard and a repeat pick leave no duplicate route', (t) async {
    final api = FakeApi([]);
    final e = await _openJob(t, api, job(JobStatus.arrived), picker: FakePicker(PickedPhoto(png, 'image/png')));
    final depth = e.nav.depth;
    await e.tap('photo-kind-before');
    final kindDepth = e.nav.depth;
    await _camera(t, e);
    expect(e.has('photo-preview'), true);
    expect(e.nav.depth, kindDepth + 1);
    await e.back();
    expect(e.has('photo-preview'), false);
    expect(e.nav.depth, kindDepth, reason: 'Back leaves the preview only');
    expect(api.calls, isEmpty, reason: 'nothing uploaded');
    await _camera(t, e);
    await e.tap('photo-discard');
    expect(e.has('photo-preview'), true, reason: 'Retake shoots again');
    expect(e.nav.depth, kindDepth + 1, reason: 'no second preview route');
    await e.back();
    expect(e.nav.depth, kindDepth);
    expect(api.calls, isEmpty);
    await e.back();
    expect(e.nav.depth, depth, reason: 'photo-kind screen pops to the job');
    expect(e.exits, 0);
  });

  testWidgets('estimate preview: Back returns to the editor with the typed data, nothing is sent', (t) async {
    final api = FakeApi([job(JobStatus.inProgress, id: 'p1')]);
    final e = await _openJob(t, api, api.jobs.first);
    await e.tap('job-price');
    await e.tap('propose-price');
    final editorDepth = e.nav.depth;
    await t.enterText(find.byKey(const Key('est-title')), 'Замена розетки');
    await e.tap('est-add-line');
    await t.enterText(find.byKey(const Key('line-title')), 'Замена розетки');
    await t.enterText(find.byKey(const Key('line-price')), '12000');
    await e.tap('line-save');
    await e.tap('est-preview');
    expect(e.has('est-preview-send'), true);
    expect(e.nav.depth, editorDepth + 1);
    await e.back();
    expect(e.has('est-preview-send'), false);
    expect(e.nav.depth, editorDepth, reason: 'preview pops one level to the editor');
    expect(find.text('Замена розетки'), findsWidgets, reason: 'draft survives');
    expect(api.calls.where((c) => c.startsWith('propose')), isEmpty, reason: 'Back never sends');
    expect(e.has('discard-dialog'), false, reason: 'the preview itself has no input to lose');
    await e.back(); // the editor has a draft: it asks before leaving
    expect(e.has('discard-dialog'), true);
    await e.tap('discard-leave');
    expect(e.exits, 0);
  });

  testWidgets('completion flow: one review route; its question and Back pop one level and never complete the job', (t) async {
    final api = FakeApi([job(JobStatus.inProgress, id: 'p1')])..paymentData = const OrderPayment(amountTenge: 9000);
    final e = await _openJob(t, api, api.jobs.first);
    final jobDepth = e.nav.depth;
    await openCompletion(t);
    expect(e.nav.depth, jobDepth + 1, reason: 'the review is one route');
    await e.tap('slide-alternative');
    expect(e.has('slide-confirm-dialog'), true);
    await e.back();
    expect(e.has('slide-confirm-dialog'), false);
    expect(e.nav.depth, jobDepth + 1, reason: 'the question closes, the review stays');
    await e.back();
    expect(e.nav.depth, jobDepth, reason: 'review -> job');
    expect(api.calls.where((c) => c.startsWith('act') || c.contains('complete')), isEmpty, reason: 'nothing completed by Back');
    expect(api.jobs.first.status, JobStatus.inProgress);
    await e.back();
    expect(e.nav.depth, jobDepth - 1);
    expect(e.exits, 0);
  });
}
