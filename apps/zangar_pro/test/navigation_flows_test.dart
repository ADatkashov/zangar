import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/pro_shell.dart';

import 'support/fake_jobs.dart' show FakeApi, job;

/// Back-stack suite driving the real [ProShell]: every pushed screen pops exactly one level on system
/// Back, nothing nested ever closes the app, dialogs close before their screen, tabs keep their state.
class _Stack extends NavigatorObserver {
  final routes = <Route<dynamic>>[];
  int get depth => routes.length;
  @override
  void didPush(Route<dynamic> r, Route<dynamic>? p) => routes.add(r);
  @override
  void didPop(Route<dynamic> r, Route<dynamic>? p) => routes.remove(r);
  @override
  void didRemove(Route<dynamic> r, Route<dynamic>? p) => routes.remove(r);
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    routes.remove(oldRoute);
    if (newRoute != null) routes.add(newRoute);
  }
}

class _Rig {
  _Rig(this.t, this.api) : nav = _Stack();
  final WidgetTester t;
  final FakeApi api;
  final _Stack nav;
  int exits = 0;
  final navKey = GlobalKey<NavigatorState>();

  Future<void> boot({Widget Function(Widget shell)? wrap}) async {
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
    final shell = ProShell(api: api, settings: AppSettings(), onSignOut: () {});
    await t.pumpWidget(
      MaterialApp(
        navigatorKey: navKey,
        navigatorObservers: [nav],
        theme: proLightTheme(),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: wrap == null ? shell : wrap(shell),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> back() async {
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
  }

  Future<void> tap(String key, {bool scroll = true}) async {
    final f = find.byKey(Key(key));
    if (scroll && f.evaluate().isEmpty) {
      final list = find.byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical).last;
      // The row may sit above the current offset: search downwards from the top.
      await t.drag(list, const Offset(0, 3000));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(f, 200, scrollable: list);
    }
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  bool shellPresent() => find.byType(ProShell, skipOffstage: false).evaluate().isNotEmpty;
  bool has(String key) => find.byKey(Key(key)).evaluate().isNotEmpty;

  /// Taps [openKey], expects exactly one more route, system Back pops exactly that one, app still open.
  Future<void> openAndBack(String openKey) async {
    final before = nav.depth;
    final top = nav.routes.last;
    await tap(openKey);
    expect(nav.depth, before + 1, reason: '$openKey pushes one route');
    expect(identical(nav.routes.last, top), false, reason: '$openKey shows a new top route');
    await back();
    expect(nav.depth, before, reason: 'Back from $openKey pops exactly one level');
    expect(exits, 0, reason: 'Back from $openKey must not close the app');
    expect(shellPresent(), true);
    expect(identical(nav.routes.last, top), true, reason: 'Back from $openKey lands on the screen that opened it');
  }
}

void main() {
  testWidgets('profile sub-screens: each pops one level back to Profile and keeps the tab', (t) async {
    final r = _Rig(t, FakeApi([]));
    await r.boot();
    await r.tap('tab-profile');
    for (final k in ['profile-data', 'profile-spec', 'profile-security', 'profile-company', 'profile-reviews', 'profile-app-settings', 'profile-help']) {
      final before = r.nav.depth;
      await r.tap(k);
      expect(t.takeException(), isNull, reason: '$k layout');
      expect(r.nav.depth, before + 1, reason: '$k pushes');
      expect(find.byKey(const Key('profile')), findsNothing, reason: '$k covers the profile');
      await r.back();
      expect(r.nav.depth, before, reason: 'Back from $k');
      expect(r.exits, 0, reason: k);
      expect(r.has('profile'), true, reason: '$k returns to the Profile tab');
    }
    // One level down: what moved under «Настройки» and «Помощь и поддержка».
    for (final (screen, rows) in [
      ('profile-app-settings', ['settings-language', 'settings-theme', 'settings-notifications']),
      ('profile-help', ['help-disputes', 'help-write-support']),
    ]) {
      await r.tap(screen);
      final depth = r.nav.depth;
      for (final k in rows) {
        await r.tap(k);
        expect(t.takeException(), isNull, reason: '$k layout');
        expect(r.nav.depth, depth + 1, reason: '$k pushes');
        await r.back();
        expect(r.nav.depth, depth, reason: 'Back from $k');
      }
      await r.back();
      expect(r.has('profile'), true, reason: screen);
    }
  });

  Future<_Rig> orders(WidgetTester t, FakeApi api) async {
    final r = _Rig(t, api);
    await r.boot();
    await r.tap('tab-orders');
    return r;
  }

  testWidgets('job details: back pops to Orders; map, problem, reschedule and photos pop one level to the job', (t) async {
    final api = FakeApi([job(JobStatus.inProgress, id: 'p1'), job(JobStatus.accepted, id: 'a1')]);
    final r = await orders(t, api);
    await r.tap('job-p1');
    expect(r.has('job-back'), true);
    expect(r.nav.depth, 2);
    await r.openAndBack('map-show');
    await r.openAndBack('job-problem-report');
    await r.openAndBack('photo-kind-before');
    await r.tap('job-price');
    await r.openAndBack('propose-price');
    await r.back(); // price -> job
    await r.back();
    expect(r.nav.depth, 1);
    expect(r.exits, 0);
    expect(r.has('tab-body-orders'), true, reason: 'job details -> Orders tab');
    await r.tap('job-a1');
    await r.openAndBack('job-reschedule-request');
    await t.dragUntilVisible(find.byKey(const Key('job-back')), find.byType(ListView).last, const Offset(0, 300));
    await r.tap('job-back');
    expect(r.nav.depth, 1, reason: 'in-app arrow pops the same single level');
    expect(r.has('tab-body-orders'), true);
  });

  testWidgets('estimate detail pops back to the job', (t) async {
    final api = FakeApi([job(JobStatus.inProgress, id: 'p1')])
      ..estimates_.add(const Estimate(id: 'e1', kind: EstimateKind.estimate, title: 'Смета', amountTenge: 5000, status: EstimateStatus.proposed));
    final r = await orders(t, api);
    await r.tap('job-p1');
    await r.tap('job-price');
    await r.openAndBack('estimate-open-e1');
  });

  Future<void> dirtyBack(_Rig r, WidgetTester t, String field, String text) async {
    final f = find.byKey(Key(field));
    if (f.evaluate().isEmpty) {
      await t.scrollUntilVisible(f, 200, scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical).last);
    }
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.enterText(find.byKey(Key(field)), text);
    await t.pumpAndSettle();
    final depth = r.nav.depth;
    await r.back();
    expect(r.has('discard-dialog'), true, reason: '$field edited: Back asks first');
    expect(r.nav.depth, depth + 1, reason: 'the dialog is the only new route');
    await r.back(); // Back while the question is open closes the question, not the form
    expect(r.has('discard-dialog'), false);
    expect(r.nav.depth, depth, reason: 'form stays after dismissing the question');
    expect(find.text(text), findsOneWidget, reason: 'typed text survives');
    await r.back();
    await r.tap('discard-leave');
    expect(r.nav.depth, depth - 1, reason: 'Leave pops the form');
    expect(r.exits, 0);
  }

  testWidgets('unsaved-form guard: problem, reschedule, estimate editor, estimate line', (t) async {
    final api = FakeApi([job(JobStatus.inProgress, id: 'p1'), job(JobStatus.accepted, id: 'a1')]);
    final r = await orders(t, api);
    await r.tap('job-p1');
    await r.tap('job-problem-report');
    await dirtyBack(r, t, 'problem-comment', 'сломался домофон');
    await r.tap('job-price');
    await r.tap('propose-price');
    await dirtyBack(r, t, 'est-title', 'Замена проводки');
    await r.tap('propose-price');
    await r.tap('est-add-line');
    await dirtyBack(r, t, 'line-title', 'Кабель');
    await r.back(); // the clean estimate editor pops silently
    await r.back(); // price -> job
    await r.back(); // job -> Orders
    await r.tap('job-a1');
    await r.tap('job-reschedule-request');
    await dirtyBack(r, t, 'reschedule-reason', 'занят');
  });

  testWidgets('unsaved-form guard: support request and availability', (t) async {
    final r = _Rig(t, FakeApi([]));
    await r.boot();
    await r.tap('tab-profile');
    await r.tap('profile-help');
    await r.tap('help-write-support');
    await r.tap('support-new');
    await dirtyBack(r, t, 'support-message', 'не работает приложение');
    await r.back();
    await r.back(); // help -> profile
    await r.tap('tab-home');
    await r.tap('availability-open');
    final depth = r.nav.depth;
    await r.back(); // untouched: leaves at once
    expect(r.nav.depth, depth - 1);
    await r.tap('availability-open');
    await r.tap('availability-screen-switch');
    await r.back();
    expect(r.has('discard-dialog'), true, reason: 'changed switch is unsaved');
    await r.tap('discard-stay');
    expect(r.nav.depth, depth);
    await r.tap('availability-back');
    expect(r.has('discard-dialog'), true, reason: 'the in-app arrow asks as well');
    await r.tap('discard-leave');
    expect(r.nav.depth, depth - 1);
    expect(r.exits, 0);
  });

  testWidgets('Back closes an open dialog or sheet first, never the screen under it (about, sign-out sheet)', (t) async {
    final api = FakeApi([job(JobStatus.accepted, id: 'a1')]);
    final r = _Rig(t, api);
    var out = 0;
    await r.boot();
    await r.tap('tab-profile');
    await r.tap('profile-app-settings');
    await r.tap('settings-about');
    expect(r.has('about-dialog'), true);
    await r.back();
    expect(r.has('about-dialog'), false);
    expect(r.has('app-settings'), true, reason: 'only the dialog closed');
    await r.tap('settings-sign-out');
    expect(r.has('logout-confirm'), true);
    await r.back();
    expect(r.has('logout-confirm'), false);
    expect(r.has('app-settings'), true, reason: 'only the sheet closed');
    expect(out, 0);
  });

  testWidgets('tabs: Orders segment and scroll survive a pushed job; Profile scroll survives a tab trip', (t) async {
    final api = FakeApi([for (var i = 0; i < 12; i++) job(i.isEven ? JobStatus.completed : JobStatus.assigned, id: 'x$i')]);
    final r = await orders(t, api);
    await r.tap('seg-history');
    expect(r.has('job-x0'), true);
    await r.tap('job-x0');
    await r.back();
    expect(r.has('job-x0'), true, reason: 'segment kept after returning from a job');
    expect(r.has('job-x1'), false, reason: 'history segment still selected');
    // The profile is short (frame 127:203883): shrink the window so that it scrolls.
    t.view.physicalSize = const Size(800, 900);
    await t.pumpAndSettle();
    await r.tap('tab-profile');
    double offset() => t.state<ScrollableState>(find.descendant(of: find.byKey(const Key('profile')), matching: find.byType(Scrollable))).position.pixels;
    await t.drag(find.byKey(const Key('profile')), const Offset(0, -600));
    await t.pumpAndSettle();
    final before = offset();
    expect(before, greaterThan(0));
    await r.tap('tab-orders');
    await r.tap('tab-profile');
    expect(offset(), closeTo(before, 40), reason: 'Profile scroll position kept across tabs');
  });
}
