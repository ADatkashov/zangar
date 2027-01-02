import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/admin_fakes.dart';

void main() {
  testWidgets('no access object: Administrators keeps the honest blocked state', (t) async {
    await pumpShell(t, null);
    await go(t, 'tab-admins');
    expect(find.byKey(const Key('blocked-state')), findsOneWidget);
    expect(find.byKey(const Key('admin-operators')), findsNothing);
  });

  testWidgets('operator without permissions: Administrators and Clients are hidden', (t) async {
    final admin = FakeAdmin(perms: {});
    final access = makeAccess(admin: admin);
    await pumpShell(t, access);
    expect(find.byKey(const Key('tab-admins')), findsNothing);
    expect(find.byKey(const Key('tab-clients')), findsNothing);
    expect(find.byKey(const Key('tab-overview')), findsNothing);
    expect(find.byKey(const Key('tab-settings')), findsOneWidget);
  });

  testWidgets('me() failure hides guarded sections instead of showing dead controls', (t) async {
    final admin = FakeAdmin()..meError = forbidden;
    await pumpShell(t, makeAccess(admin: admin));
    expect(find.byKey(const Key('tab-admins')), findsNothing);
  });

  testWidgets('AUDIT_READ only: audit tab, no operators tab, no invite', (t) async {
    final access = makeAccess(admin: FakeAdmin(perms: {'AUDIT_READ'}));
    await pumpShell(t, access);
    await go(t, 'tab-admins');
    expect(find.byKey(const Key('admin-tab-operators')), findsNothing);
    expect(find.byKey(const Key('admin-tab-audit')), findsOneWidget);
    expect(find.byKey(const Key('admin-invite')), findsNothing);
    expect(find.byKey(const Key('admin-audit')), findsOneWidget);
  });

  testWidgets('ADMINS_MANAGE only: operators tab, no audit tab', (t) async {
    final access = makeAccess(admin: FakeAdmin(perms: {'ADMINS_MANAGE'}));
    await pumpShell(t, access);
    await go(t, 'tab-admins');
    expect(find.byKey(const Key('admin-tab-operators')), findsOneWidget);
    expect(find.byKey(const Key('admin-tab-audit')), findsNothing);
    expect(find.byKey(const Key('admin-invite')), findsOneWidget);
  });

  testWidgets('reset on sign-out forgets permissions', (t) async {
    final access = makeAccess();
    await pumpShell(t, access);
    expect(find.byKey(const Key('tab-admins')), findsOneWidget);
    access.reset();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('tab-admins')), findsNothing);
  });

  testWidgets('Back from Administrators goes Home, not out of the app', (t) async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      calls.add(c);
      return null;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await pumpShell(t, makeAccess());
    await go(t, 'tab-admins');
    expect(find.byKey(const Key('admin-operators')), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('admin-operators')), findsNothing);
    expect(calls.any((c) => c.method == 'SystemNavigator.pop'), isFalse);
  });
}
