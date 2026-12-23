import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_shell.dart';

import 'catalog_test.dart' show FakeCatalog;
import 'onboarding_test.dart' show FakePartners;
import 'support/admin_fakes.dart';
import 'support/shot.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi;

/// Opt-in design captures (ZANGAR_SHOTS, ZANGAR_FONTS, ZANGAR_DESIGN_FONTS): Administrators 102/107/106 and the client card 010-014.
Widget _shell(ControlAccess access) => ListenableBuilder(
  listenable: access,
  builder: (context, _) => ControlShell(
    api: FakeApi([]),
    partners: FakePartners(),
    support: FakeSupport(),
    catalog: FakeCatalog(),
    access: access,
    settings: AppSettings(),
    onSignOut: () {},
  ),
);

void main() {
  const wide = Size(1672, 941);
  const phone = Size(390, 844);
  final shots = <String, (Size, ThemeMode, String, List<String>)>{
    'ctrl-admins-list-wide': (wide, ThemeMode.light, 'ru', ['tab-admins']),
    'ctrl-admins-list-dark': (wide, ThemeMode.dark, 'ru', ['tab-admins']),
    'ctrl-admins-list-phone': (phone, ThemeMode.light, 'ru', ['tab-admins']),
    'ctrl-admins-audit-wide': (wide, ThemeMode.light, 'ru', ['tab-admins', 'admin-tab-audit']),
    'ctrl-admins-audit-phone': (phone, ThemeMode.light, 'ru', ['tab-admins', 'admin-tab-audit']),
    'ctrl-admins-sessions-wide': (wide, ThemeMode.light, 'ru', ['tab-admins', 'admin-tab-sessions']),
    'ctrl-admins-list-kk': (wide, ThemeMode.light, 'kk', ['tab-admins']),
    'ctrl-client-card-wide': (wide, ThemeMode.light, 'ru', ['tab-clients', 'client-u1']),
    'ctrl-client-card-dark': (wide, ThemeMode.dark, 'ru', ['tab-clients', 'client-u1']),
    'ctrl-client-card-phone': (phone, ThemeMode.light, 'ru', ['tab-clients', 'client-u1']),
    'ctrl-client-orders-wide': (wide, ThemeMode.light, 'ru', ['tab-clients', 'client-u1', 'card-tab-orders']),
    'ctrl-client-addresses-wide': (wide, ThemeMode.light, 'ru', ['tab-clients', 'client-u1', 'card-tab-addresses']),
    'ctrl-client-blocked-wide': (wide, ThemeMode.light, 'ru', ['tab-clients', 'client-u1', 'client-block', 'reason-field!блок', 'reason-confirm']),
    'ctrl-clients-list-blocked-wide': (wide, ThemeMode.light, 'ru', ['tab-clients']),
  };
  for (final e in shots.entries) {
    testWidgets('capture ${e.key}', skip: !shotsEnabled, (t) async {
      final (size, mode, lang, steps) = e.value;
      final dir = FakeDirectory();
      if (e.key.contains('blocked')) dir.blockedSubjects = {'u1'};
      final access = makeAccess(admin: FakeAdmin(), directory: dir);
      await captureScreen(t, e.key, _shell(access), logical: size, mode: mode, locale: Locale(lang), settle: (t) async {
        await access.load();
        await t.pumpAndSettle();
        for (final s in steps) {
          if (s.startsWith('reason-field!')) {
            await t.enterText(find.byKey(const Key('reason-field')), s.split('!').last);
            await t.pump();
          } else {
            await go(t, s);
          }
        }
      });
    });
  }
}
