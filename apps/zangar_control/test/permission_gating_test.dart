import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/admin_fakes.dart';

/// Actions the server refuses for a role are not offered to it (ADR-016).
void main() {
  Future<void> openCategories(WidgetTester t, Set<String> perms) async {
    await pumpShell(t, makeAccess(admin: FakeAdmin(perms: perms)));
    await go(t, 'tab-catalog');
    await t.tap(find.byKey(const Key('cat-seg-categories')));
    await t.pumpAndSettle();
  }

  testWidgets('category editing needs CATALOG_WRITE', (t) async {
    await openCategories(t, {'ORDERS_READ'});
    expect(find.byKey(const Key('categories-list')), findsOneWidget);
    expect(find.byKey(const Key('category-add')), findsNothing);
  });

  testWidgets('category editing is offered with CATALOG_WRITE', (t) async {
    await openCategories(t, {'ORDERS_READ', 'CATALOG_WRITE'});
    expect(find.byKey(const Key('category-add')), findsOneWidget);
  });

  testWidgets('creating a company needs PARTNERS_MANAGE', (t) async {
    await pumpShell(t, makeAccess(admin: FakeAdmin(perms: {'ORDERS_READ'})));
    await go(t, 'tab-business');
    expect(find.byKey(const Key('biz-refresh')), findsOneWidget);
    expect(find.byKey(const Key('biz-create-partner')), findsNothing);
  });

  testWidgets('creating a company is offered with PARTNERS_MANAGE', (t) async {
    await pumpShell(t, makeAccess(admin: FakeAdmin(perms: {'ORDERS_READ', 'PARTNERS_MANAGE'})));
    await go(t, 'tab-business');
    expect(find.byKey(const Key('biz-create-partner')), findsOneWidget);
  });

  testWidgets('a failed permission load is shown and can be retried', (t) async {
    final admin = FakeAdmin(perms: {'ADMINS_MANAGE'})..meError = Exception('timeout');
    await pumpShell(t, makeAccess(admin: admin));
    expect(find.byKey(const Key('access-failed')), findsOneWidget);
    admin.meError = null;
    await t.tap(find.byKey(const Key('access-retry')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('access-failed')), findsNothing);
  });

  testWidgets('a marketing role lands on what it may read, not on a refused overview', (t) async {
    await pumpShell(t, makeAccess(admin: FakeAdmin(perms: {'MARKETING_READ'})));
    expect(find.byKey(const Key('tab-marketing')), findsOneWidget);
    expect(find.byKey(const Key('tab-overview')), findsNothing);
    expect(find.byKey(const Key('tab-finance')), findsNothing);
    expect(find.byKey(const Key('tab-clients')), findsNothing);
    expect(find.byKey(const Key('tab-orders')), findsNothing);
    expect((t.widget(find.byKey(const Key('shell-title'))) as Text).data, 'Маркетинг');
    expect(find.byKey(const Key('tab-settings')), findsOneWidget);
  });

  testWidgets('finance and clients sections follow their own read permissions', (t) async {
    await pumpShell(t, makeAccess(admin: FakeAdmin(perms: {'ORDERS_READ', 'FINANCE_READ'})));
    expect(find.byKey(const Key('tab-finance')), findsOneWidget);
    expect(find.byKey(const Key('tab-clients')), findsNothing);
    expect(find.byKey(const Key('tab-marketing')), findsNothing);
  });

  testWidgets('support requests need DISPUTES_RESOLVE', (t) async {
    await pumpShell(t, makeAccess(admin: FakeAdmin(perms: {'ORDERS_READ'})));
    await t.tap(find.byKey(const Key('tab-disputes-support')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('seg-disputes')), findsOneWidget);
    expect(find.byKey(const Key('seg-support')), findsNothing);
  });
}
