import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_shell.dart';
import 'package:zangar_design/zangar_design.dart';

import 'onboarding_test.dart' show FakePartners;
import 'ui_test.dart' show FakeApi;
import 'support_test.dart' show FakeSupport;

class FakeOrders implements ControlOrdersApi {
  final calls = <String>[];
  final viewed = <String>[];

  static final order = ControlOrder(id: 'o1', status: 'completed', serviceTitle: 'Электрик', partnerName: 'Мастер ТОО', specialistName: 'Ерлан', slot: DateTime(2026, 12, 8, 10), street: 'Абая 10', apartment: '25', createdAt: DateTime(2026, 12, 7, 9));

  @override
  Future<List<ControlOrder>> list({String? status}) async {
    calls.add('list:${status ?? 'all'}');
    return status == null || status == 'completed' ? [order] : [];
  }

  @override
  Future<List<AuditEvent>> events(String id) async => [AuditEvent(action: 'create', actorRole: 'consumer', toStatus: 'pending', at: DateTime(2026, 12, 7, 9)), AuditEvent(action: 'complete', actorRole: 'pro', fromStatus: 'in_progress', toStatus: 'completed', at: DateTime(2026, 12, 8, 12))];

  @override
  Future<List<ControlPhoto>> photos(String id) async => const [ControlPhoto(id: 'p1', kind: 'after', sizeBytes: 2048)];

  @override
  Future<String> photoViewUrl(String id, String photoId) async {
    viewed.add(photoId);
    throw StateError('storage off');
  }
}

void main() {
  testWidgets('orders: list from the server, status filter, history and photos of an order', (t) async {
    t.view.physicalSize = const Size(800, 1600);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    final orders = FakeOrders();
    await t.pumpWidget(MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: ControlShell(api: FakeApi([]), partners: FakePartners(), support: FakeSupport(), orders: orders, settings: AppSettings(), onSignOut: () {}),
    ));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tab-orders')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-o1')), findsOneWidget);
    expect(find.text('Мастер ТОО · 08.12.2026, 10:00'), findsOneWidget);
    await t.tap(find.byKey(const Key('filter-pending')));
    await t.pumpAndSettle();
    expect(orders.calls, ['list:all', 'list:pending']);
    expect(find.byKey(const Key('orders-empty')), findsOneWidget);
    await t.tap(find.byKey(const Key('filter-all')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('order-o1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('event-1')), findsOneWidget);
    expect(find.textContaining('Создан · Ожидает'), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('evidence-p1')));
    await t.tap(find.byKey(const Key('evidence-p1')));
    await t.pumpAndSettle();
    expect(orders.viewed, ['p1']);
    expect(find.text('Не удалось открыть фото.'), findsOneWidget);
  });
}
