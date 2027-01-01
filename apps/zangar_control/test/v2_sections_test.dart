import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/reviews/reviews_api.dart' show ControlReview;
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_backends.dart';
import 'package:zangar_control/shell/control_shell.dart';
import 'package:zangar_design/zangar_design.dart';

import 'catalog_test.dart' show FakeAccountSecurity, FakeCatalog;
import 'onboarding_test.dart' show FakePartners;
import 'reviews_test.dart' show FakeReviews;
import 'support/admin_fakes.dart';
import 'support/notice_fakes.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi;
import 'wiring_screens_test.dart' show FakeRequests;

const _pending = ControlReview(
  id: 'r9', bookingId: 'o2', orderNumber: 'Z-100501', serviceTitle: 'Электрик', partnerName: 'Мастер ТОО', rating: 4,
  comment: 'Хорошо', punctual: true, quality: true, tidy: true, published: false, createdAt: '2026-12-14T10:00:00Z',
);

Future<void> _pump(WidgetTester t, {FakeNoticeOrders? orders, FakeReviews? reviews, FakeRequests? requests, bool audit = true}) async {
  t.view.physicalSize = const Size(1487, 1058);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  final access = makeAccess(admin: audit ? FakeAdmin() : FakeAdmin(perms: {'ADMINS_MANAGE'}));
  final client = orders ?? FakeNoticeOrders();
  final settings = AppSettings();
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: ControlBackends(
      specialistRequests: requests,
      child: ListenableBuilder(
        listenable: access,
        builder: (context, _) => ControlShell(
          api: FakeApi([]), partners: FakePartners(), support: FakeSupport(), catalog: FakeCatalog(),
          orders: client, reviews: reviews, access: access,
          accountSecurity: FakeAccountSecurity(), settings: settings, onSignOut: () {},
        ),
      ),
    ),
  ));
  await access.load();
  await t.pumpAndSettle();
}

Future<void> _go(WidgetTester t, String key) async {
  if (find.byKey(Key(key)).evaluate().isEmpty) {
    final menu = find.descendant(of: find.byKey(const Key('control-sidebar')), matching: find.byType(Scrollable));
    await t.drag(menu, const Offset(0, 3000));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(Key(key)), 120, scrollable: menu);
  }
  await t.ensureVisible(find.byKey(Key(key)));
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('moderation: a specialist request is decided and a review published from their cards', (t) async {
    final requests = FakeRequests();
    final reviews = FakeReviews()..items = [_pending];
    await _pump(t, requests: requests, reviews: reviews);
    await _go(t, 'tab-moderation');
    // V3.1 names the queue row after the specialist.
    expect(find.descendant(of: find.byKey(const Key('spq-r1')), matching: find.text('Руслан А.')), findsOneWidget);
    await t.tap(find.byKey(const Key('spq-approve-r1')));
    await t.pumpAndSettle();
    expect(requests.decisions, ['r1:approved:']);

    await _go(t, 'mod-reviews');
    await t.tap(find.byKey(const Key('mod-publish-r9')));
    await t.pumpAndSettle();
    expect(reviews.publishCalls, isNotEmpty);
  });

  testWidgets('moderation: a queue that fills a whole request says more may exist', (t) async {
    final reviews = FakeReviews()..items = List.filled(200, _pending);
    await _pump(t, requests: FakeRequests(), reviews: reviews);
    await _go(t, 'tab-moderation');
    await _go(t, 'mod-reviews');
    expect(find.byKey(const Key('mod-capped')), findsOneWidget);
  });

  testWidgets('sidebar: sections stand under the V3.1 group headings', (t) async {
    await _pump(t);
    final menu = find.byKey(const Key('control-sidebar'));
    for (final title in ['Очереди', 'Записи', 'Витрина']) {
      expect(find.descendant(of: menu, matching: find.text(title)), findsOneWidget);
    }
  });

  testWidgets('notifications: the unread alert is marked read and opens its order', (t) async {
    final orders = FakeNoticeOrders();
    await _pump(t, orders: orders);
    await _go(t, 'tab-notifications');
    expect(find.text('Открыт спор · Z-100500'), findsOneWidget);
    await t.tap(find.byKey(const Key('ntf-read-all')));
    await t.pumpAndSettle();
    expect(orders.read, isTrue);
    expect(find.byKey(const Key('ntf-read-all')), findsNothing);
    await t.tap(find.byKey(const Key('ntf-1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('tab-estimate')), findsOneWidget);
  });

  testWidgets('audit and security are entries of their own', (t) async {
    await _pump(t);
    await _go(t, 'tab-audit');
    expect(find.byKey(const Key('section-audit')), findsOneWidget);
    await _go(t, 'tab-security');
    expect(find.byKey(const Key('set-security-card')), findsOneWidget);
    await _go(t, 'tab-settings');
    expect(find.byKey(const Key('set-security-card')), findsNothing);
  });

  testWidgets('without AUDIT_READ the audit entry is not offered', (t) async {
    await _pump(t, audit: false);
    expect(find.byKey(const Key('tab-audit')), findsNothing);
  });
}
