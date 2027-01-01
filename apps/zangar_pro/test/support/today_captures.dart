import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart' show Feed;
import 'package:zangar_pro/beauty/workspaces.dart';
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/pro_shell.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

import 'fake_beauty.dart';
import 'fake_jobs.dart' show FakeApi;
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
