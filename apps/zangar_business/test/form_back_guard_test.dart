import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/decline_screen.dart';
import 'package:zangar_business/ui/estimate_edit_screen.dart';

import 'work_report_test.dart' show WorkFake;

/// Back audit: the estimate editor and the decline flow keep typed input behind the central unsaved-changes guard.
Widget _host(void Function(BuildContext) open) => MaterialApp(
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Builder(
        builder: (c) => Scaffold(body: TextButton(key: const Key('open'), onPressed: () => open(c), child: const Text('root'))),
      ),
    );

void main() {
  final slot = DateTime(2026, 12, 20, 15);
  final order = Order(
    id: 'o1', status: OrderStatus.inProgress, serviceTitle: 'Замена', slot: slot, slotMinutes: 120, street: 'ул. Абая', apartment: '1',
    version: 1, serviceId: 's1', specialistId: 'sp1', orderNumber: 'HS-1', priceType: 'fixed', priceFrom: 1000, currency: 'KZT',
  );
  final est = OrderEstimate(
    id: 'e1', extra: false, title: 'Смета', amountTenge: 1000, status: EstimateStatus.proposed, createdAt: slot,
    lines: const [EstimateLine(id: 'l1', kind: 'service', title: 'Работа', qty: 1, unit: 'усл', unitPriceTenge: 1000, lineTotalTenge: 1000, position: 0)],
  );

  Future<void> back(WidgetTester t) async {
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
  }

  testWidgets('estimate editor: clean Back leaves, edited Back asks, stay keeps', (t) async {
    final api = WorkFake([order]);
    await t.pumpWidget(_host((c) => Navigator.of(c).push(MaterialPageRoute<bool>(builder: (_) => EstimateEditScreen(api: api, order: order, estimate: est)))));
    await t.tap(find.byKey(const Key('open')));
    await t.pumpAndSettle();
    await back(t);
    expect(find.byKey(const Key('estimate-edit-form')), findsNothing);

    await t.tap(find.byKey(const Key('open')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('edit-note')), 'правка');
    await t.pumpAndSettle();
    await back(t);
    expect(find.byKey(const Key('discard-stay')), findsOneWidget);
    await t.tap(find.byKey(const Key('discard-stay')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('estimate-edit-form')), findsOneWidget);
    await back(t);
    await t.tap(find.byKey(const Key('discard-leave')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('estimate-edit-form')), findsNothing);
  });

  testWidgets('decline screen: typed comment asks before leaving; cancel button leaves', (t) async {
    t.view.physicalSize = const Size(800, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(_host((c) => showDeclineScreen(c, order)));
    await t.tap(find.byKey(const Key('open')));
    await t.pumpAndSettle();
    await back(t);
    expect(find.byKey(const Key('decline-screen')), findsNothing);

    await t.tap(find.byKey(const Key('open')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('decline-comment')), 'причина');
    await t.pumpAndSettle();
    await back(t);
    expect(find.byKey(const Key('discard-leave')), findsOneWidget);
    await t.tap(find.byKey(const Key('discard-leave')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('decline-screen')), findsNothing);
  });
}
