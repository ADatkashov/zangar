import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart' show CityTime, Feed;
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/beauty/workspaces.dart';
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/pro_shell.dart';
import 'package:zangar_pro/shell/splash.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

import 'fake_beauty.dart';
import 'fake_jobs.dart' show FakeApi, job;
import 'shot.dart';

/// The empty «Сегодня» of frames 127:204344 / 127:206649, with an unread bell, for one and for both domains.
void registerTodayCaptures() {
  Widget shell() => ProShell(
    api: FakeApi([])..feedData = const Feed(unread: 1, items: []),
    settings: AppSettings(),
    onSignOut: () {},
  );
  Future<void> capture(
    WidgetTester t,
    String name,
    Widget Function() screen, {
    Size logical = const Size(390, 844),
  }) async {
    for (final (suffix, mode) in [('', ThemeMode.light), ('_dark', ThemeMode.dark)]) {
      await captureScreen(t, '$name$suffix', screen(), logical: logical, mode: mode, statusInset: 44);
      await t.pumpWidget(const SizedBox());
    }
    await captureScreen(
      t,
      '${name}_320',
      screen(),
      logical: const Size(320, 640),
      textScale: 2,
      locale: const Locale('kk'),
    );
    await t.pumpWidget(const SizedBox());
  }

  DateTime at(int hour) {
    final now = CityTime.now();
    return DateTime(now.year, now.month, now.day, hour);
  }

  Job order(String id, JobStatus status, int hour, String title, String number) => job(
    status,
    id: id,
    slot: at(hour),
    title: title,
    orderNumber: number,
    customerName: 'Алия Н.',
    note: 'Течёт под раковиной',
  );
  ProShell withJobs(List<Job> jobs, {bool available = true, int unread = 0}) {
    final api = FakeApi(jobs)..feedData = Feed(unread: unread, items: const []);
    if (!available) api.setAvailability(false);
    return ProShell(api: api, settings: AppSettings(), onSignOut: () {});
  }

  // Frames 127:202325, 127:203593 and 127:202559.
  testWidgets('capture today accepted, off the line and new assignment', skip: !shotsEnabled, (t) async {
    final later = order('b', JobStatus.accepted, 17, 'Установка розетки', 'Z-100047');
    await capture(
      t,
      'v31_today_accepted',
      () => withJobs([order('a', JobStatus.accepted, 14, 'Замена смесителя', 'Z-100042'), later], unread: 1),
    );
    await capture(t, 'v31_today_off', () => withJobs([later], available: false, unread: 1));
    await capture(
      t,
      'v31_today_new',
      () => withJobs([order('a', JobStatus.assigned, 14, 'Замена смесителя', 'Z-100042'), later], unread: 1),
    );
  });

  testWidgets('capture v31 splash', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'v31_splash',
      const SplashScreen(),
      logical: const Size(390, 844),
      settle: (t) => t.pump(),
    );
    await t.pumpWidget(const SizedBox());
    await captureScreen(
      t,
      'v31_splash_320',
      const SplashScreen(),
      logical: const Size(320, 568),
      textScale: 2,
      locale: const Locale('kk'),
      settle: (t) => t.pump(),
    );
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('capture today empty', skip: !shotsEnabled, (t) async {
    await capture(t, 'v31_today_empty', shell);
  });

  testWidgets('capture today empty with both domains', skip: !shotsEnabled, (t) async {
    await capture(t, 'v31_today_empty_domains', () {
      final workspaces = ProWorkspaces(
        beauty: FakeBeauty().workspace(homeServices: Membership.member),
        home: shell,
        beautyShell: (_) => const SizedBox(),
      );
      addTearDown(workspaces.dispose);
      return workspaces.build(() {});
    });
  });
}
