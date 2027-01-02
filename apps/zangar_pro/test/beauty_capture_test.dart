import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/beauty/invite.dart';
import 'package:zangar_pro/beauty/shell.dart';
import 'package:zangar_pro/beauty/workspaces.dart';
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/pro_shell.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

import 'support/fake_beauty.dart';
import 'support/fake_jobs.dart' show FakeApi;
import 'support/shot.dart';

/// Captures of the Beauty screens at the size of the Design V2 reference (opt-in, see `support/shot.dart`).
const _screens = <String, List<String>>{
  'home': [],
  'bookings': ['beauty-tab-bookings'],
  'calendar': ['beauty-tab-calendar'],
  'calendar-week': ['beauty-tab-calendar', 'calendar-week'],
  'income': ['beauty-tab-income'],
  'profile': ['beauty-tab-profile'],
  'detail': ['visit-1'],
  'notifications': ['beauty-bell'],
  'reviews': ['beauty-tab-profile', 'beauty-reviews'],
  'schedule': ['beauty-tab-profile', 'beauty-schedule'],
  'invite': ['beauty-tab-profile', 'beauty-profile-invite'],
  'settings': ['beauty-tab-profile', 'beauty-settings'],
};

Future<void> _settle(WidgetTester t, List<String> taps) async {
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('domain-switch')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('domain-beauty')));
  await t.pumpAndSettle();
  for (final key in taps) {
    final finder = find.byKey(Key(key));
    await t.ensureVisible(finder);
    await t.pumpAndSettle();
    await t.tap(finder);
    await t.pumpAndSettle();
  }
}

void main() {
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final entry in _screens.entries) {
      testWidgets('capture ${entry.key} ${mode.name}', (t) async {
        final beauty = FakeBeauty(withClient: true).workspace(homeServices: Membership.member);
        final workspaces = ProWorkspaces(
          beauty: beauty,
          home: () => ProShell(api: FakeApi([]), settings: AppSettings(), onSignOut: () {}),
          beautyShell: (_) => BeautyProShell(beauty: beauty, settings: AppSettings(), onSignOut: () {}),
        );
        addTearDown(workspaces.dispose);
        await captureScreen(
          t,
          '${entry.key}-${mode.name}',
          BeautyInviteScope(
            api: beauty.api,
            isSpecialist: () => true,
            onJoined: () async {},
            child: workspaces.build(() {}),
          ),
          logical: const Size(390, 844),
          mode: mode,
          statusInset: 34,
          settle: (t) => _settle(t, entry.value),
        );
      }, skip: !shotsEnabled);
    }
  }
}
