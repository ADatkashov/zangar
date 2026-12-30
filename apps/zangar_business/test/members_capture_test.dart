import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/access/partner_access.dart';
import 'package:zangar_business/ui/members_screen.dart';
import 'package:zangar_business/ui/team_screen.dart';

import 'members_fixtures.dart';
import 'support/shot.dart';

Widget _scoped(Widget child) => PartnerAccessScope(permissions: ownerPermissions, child: child);

Future<void> _openDialog(WidgetTester t) async {
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('member-remove-staff-1')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('team menu with members', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'after_team_menu', _scoped(TeamScreen(api: FakeMembersApi())), settle: (t) async {
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('team-menu')));
      await t.pumpAndSettle();
    });
  });

  testWidgets('members list and removal', skip: !shotsEnabled, (t) async {
    for (final (lang, mode) in [('ru', ThemeMode.light), ('kk', ThemeMode.light), ('en', ThemeMode.dark)]) {
      final api = FakeMembersApi();
      Widget screen() => _scoped(MembersScreen(members: api, orders: api));
      await captureScreen(t, 'after_members_${lang}_${mode.name}', screen(), locale: Locale(lang), mode: mode);
      await captureScreen(t, 'after_dialog_${lang}_${mode.name}', screen(), locale: Locale(lang), mode: mode, settle: _openDialog);
      await t.pumpWidget(const SizedBox());
    }
  });
}
