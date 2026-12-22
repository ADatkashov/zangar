import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/pro_shell.dart';
import 'package:zangar_pro/ui/job_decline_screen.dart';
import 'package:zangar_pro/ui/pro_unsaved_guard.dart';

import 'support/fake_jobs.dart' show FakeApi, job;

/// Navigation regression suite: system Back must never close the app from a nested
/// place, and forms with typed data must ask before they are left.
class _App extends StatelessWidget {
  const _App({required this.home});
  final Widget home;
  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: zangarLightTheme(),
    locale: const Locale('ru'),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: home,
  );
}

/// Counts how many times the platform was told to close the app.
int _exits = 0;

void _watchExit(WidgetTester t) {
  _exits = 0;
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'SystemNavigator.pop') _exits++;
    return null;
  });
  addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
}

Future<void> _systemBack(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await t.pumpAndSettle();
}

Future<void> _boot(WidgetTester t, Widget w) async {
  t.view.physicalSize = const Size(800, 1600);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(w);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('back from Orders/Schedule/Profile returns to Home; only Home exits the app', (t) async {
    _watchExit(t);
    final api = FakeApi([job(JobStatus.assigned, id: 'o1')]);
    await _boot(t, _App(home: ProShell(api: api, settings: AppSettings(), onSignOut: () {})));
    for (final k in ['tab-orders', 'tab-schedule', 'tab-profile']) {
      await t.tap(find.byKey(Key(k)));
      await t.pumpAndSettle();
      await _systemBack(t);
      expect(_exits, 0, reason: 'back from $k must not close the app');
      expect(find.byKey(const Key('tab-body-home-1')).evaluate().isNotEmpty || find.byKey(const Key('tab-body-home')).evaluate().isNotEmpty, true, reason: '$k -> Home');
    }
    await _systemBack(t);
    expect(_exits, 1, reason: 'Home is the root: back exits per OS rules');
  });

  testWidgets('a dirty form asks before leaving; stay keeps it, leave pops; clean form pops silently', (t) async {
    final api = FakeApi([job(JobStatus.assigned, id: 'o1')]);
    final j = job(JobStatus.assigned, id: 'o1');
    await _boot(
      t,
      _App(
        home: Builder(
          builder: (c) => Scaffold(
            body: TextButton(
              key: const Key('open'),
              onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => JobDeclineScreen(api: api, job: j))),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    // clean: back leaves at once, no dialog
    await t.tap(find.byKey(const Key('open')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('decline-comment')), findsOneWidget);
    await _systemBack(t);
    expect(find.byKey(const Key('discard-dialog')), findsNothing);
    expect(find.byKey(const Key('decline-comment')), findsNothing);

    // dirty: dialog, stay
    await t.tap(find.byKey(const Key('open')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('decline-comment')));
    await t.enterText(find.byKey(const Key('decline-comment')), 'не смогу приехать');
    await t.pumpAndSettle();
    await _systemBack(t);
    expect(find.byKey(const Key('discard-dialog')), findsOneWidget);
    await t.tap(find.byKey(const Key('discard-stay')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('decline-comment')), findsOneWidget);
    expect(find.text('не смогу приехать'), findsOneWidget, reason: 'typed text survives Stay');

    // dirty: back again, leave
    await _systemBack(t);
    await t.tap(find.byKey(const Key('discard-leave')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('decline-comment')), findsNothing);
    expect(find.byKey(const Key('open')), findsOneWidget);
  });

  testWidgets('ProUnsavedGuard never blocks a programmatic pop after a successful submit', (t) async {
    await _boot(
      t,
      _App(
        home: Builder(
          builder: (c) => Scaffold(
            body: TextButton(
              key: const Key('open'),
              onPressed: () => Navigator.of(c).push(
                MaterialPageRoute<void>(
                  builder: (_) => ProUnsavedGuard(
                    isDirty: () => true,
                    child: Scaffold(body: Builder(builder: (c2) => TextButton(key: const Key('submit'), onPressed: () => Navigator.of(c2).pop(), child: const Text('ok')))),
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.byKey(const Key('open')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('submit')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('discard-dialog')), findsNothing);
    expect(find.byKey(const Key('open')), findsOneWidget);
  });

  testWidgets('Orders segment survives a trip to another tab', (t) async {
    final api = FakeApi([job(JobStatus.assigned, id: 'o1'), job(JobStatus.completed, id: 'o2')]);
    await _boot(t, _App(home: ProShell(api: api, settings: AppSettings(), onSignOut: () {})));
    await t.tap(find.byKey(const Key('tab-orders')));
    await t.pumpAndSettle();
    final seg = find.byKey(const Key('seg-history'));
    expect(seg, findsOneWidget);
    await t.ensureVisible(seg);
    await t.pumpAndSettle();
    await t.tap(seg);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tab-profile')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tab-orders')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('seg-history')), findsOneWidget);
  });
}
