import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';

import 'order_fixtures.dart';

void main() {
  testWidgets('assigned order shows the specialist estimates read-only and reschedules through the server grid', (t) async {
    final api = FakeApi([order(OrderStatus.assigned, sp: 'sp1')])
      ..estimateData = const [
        OrderEstimate(id: 'e1', extra: false, title: 'Замена розетки', amountTenge: 5000, status: EstimateStatus.approved),
      ]
      ..slotData = [
        OrderSlot(start: '2026-12-09T11:00:00+05:00', at: DateTime(2026, 12, 9, 11), available: true),
        OrderSlot(start: '2026-12-09T12:00:00+05:00', at: DateTime(2026, 12, 9, 12), available: false),
      ];
    await pump(t, api);
    await openCard(t, 'o1');
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('estimate-e1')), 120);
    expect(find.text('Замена розетки'), findsOneWidget);
    expect(find.text('Согласовано на сумму: 5000 ₸'), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('action-reschedule')));
    await t.tap(find.byKey(const Key('action-reschedule')));
    await t.pumpAndSettle();
    // BZ-V3-052: the free times are on the page; a taken one cannot be pressed.
    final taken = find.byKey(const Key('slot-2026-12-09T12:00:00+05:00'));
    expect(t.widget<InkWell>(find.descendant(of: taken, matching: find.byType(InkWell))).onTap, isNull);
    await t.tap(find.byKey(const Key('slot-2026-12-09T11:00:00+05:00')));
    await t.pump();
    await t.ensureVisible(find.byKey(const Key('reschedule-reason-field')));
    await t.tap(find.byKey(const Key('reschedule-reason-field')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('reschedule-reason-master_busy')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('reschedule-confirm')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('reschedule-confirm')));
    await t.pumpAndSettle();
    expect(api.calls, contains('reschedule:o1:2026-12-09T11:00:00+05:00:master_busy'));
  });

  testWidgets('estimate card opens the estimate detail and history header opens the chronology', (t) async {
    final api = FakeApi([order(OrderStatus.assigned, sp: 'sp1')])
      ..estimateData = [
        OrderEstimate(
          id: 'e1',
          extra: false,
          title: 'Замена розетки',
          amountTenge: 5000,
          status: EstimateStatus.proposed,
          createdAt: DateTime(2026, 12, 8, 14, 32),
          lines: const [
            EstimateLine(
              id: 'l1',
              kind: 'service',
              title: 'Замена розетки',
              qty: 1,
              unit: 'шт',
              unitPriceTenge: 5000,
              lineTotalTenge: 5000,
              position: 0,
            ),
          ],
        ),
      ];
    await pump(t, api);
    await openCard(t, 'o1');
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('estimate-e1')), 120);
    await t.ensureVisible(find.byKey(const Key('estimate-e1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('estimate-e1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('estimate-detail-total')), findsOneWidget);
    expect(find.text('Смета по заказу'), findsOneWidget);
    await t.tap(find.byWidgetPredicate((w) => w is BackButton || w.key == const Key('biz-back') || (w is ZV31IconButton && w.glyph == ZV31Glyph.arrowLeft)));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('history-open')), 120);
    await t.tap(find.byKey(const Key('history-open')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-history-screen')), findsOneWidget);
    expect(find.byKey(const Key('history-comments-row')), findsOneWidget);
  });

  testWidgets('completed order shows the customer review and the report with the decision', (t) async {
    final api = FakeApi([order(OrderStatus.completed, sp: 'sp1')])
      ..feedbackData = OrderFeedback(
        review: OrderReview(rating: 4, comment: 'Быстро и аккуратно', createdAt: DateTime(2026, 12, 8, 12)),
        disputes: [
          OrderDispute(
            reason: 'price',
            description: 'Цена выше',
            status: DisputeStatus.resolved,
            resolution: 'Возврат',
            createdAt: DateTime(2026, 12, 8, 13),
          ),
        ],
      );
    await pump(t, api);
    await openCard(t, 'o1');
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('feedback-review')), 120);
    expect(find.byKey(const Key('feedback-review')), findsOneWidget);
    expect(find.text('Быстро и аккуратно'), findsOneWidget);
    expect(find.byIcon(Icons.star), findsNWidgets(4));
    expect(find.text('Цена'), findsOneWidget);
    expect(find.text('Решено в пользу клиента'), findsOneWidget);
    expect(find.text('Возврат'), findsOneWidget);
  });

  testWidgets(
    'assigned order lists the uploaded photos; opening one asks for a fresh URL each time and says when storage is off',
    (t) async {
      final api = FakeApi([order(OrderStatus.assigned, sp: 'sp1')])
        ..photoList = const [OrderPhoto(id: 'p1', kind: 'before', sizeBytes: 2048)];
      await pump(t, api);
      await openCard(t, 'o1');
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('inline-photo-p1')), 100);
      await t.pumpAndSettle();
      expect(find.text('Фото с места работ'), findsOneWidget);
      // Inline thumb opens the full report (ref 27); each opening asks for a fresh URL.
      await t.tap(find.byKey(const Key('inline-photo-p1')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('order-photos-screen')), findsOneWidget);
      await t.tap(find.byKey(const Key('report-photo-p1')));
      await t.pumpAndSettle();
      expect(find.text('Не удалось открыть фото.'), findsOneWidget);
      await t.tap(find.text('Закрыть'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('report-photo-p1')));
      await t.pumpAndSettle();
      expect(find.text('Не удалось открыть фото.'), findsOneWidget);
      // Inline preview + report thumb + one fresh URL per opening.
      expect(api.viewed, ['p1', 'p1', 'p1', 'p1']);
    },
  );

  testWidgets('completed order without feedback says so; failure offers a retry; open orders do not load feedback', (t) async {
    final api = FakeApi([order(OrderStatus.completed)])..feedbackError = const OrdersApiException(502, 'http_502');
    await pump(t, api);
    await openCard(t, 'o1');
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('feedback-failed')), 200);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('feedback-failed')), findsOneWidget);
    api.feedbackError = null;
    await t.ensureVisible(find.byKey(const Key('feedback-retry')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('feedback-retry')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('feedback-none')), findsOneWidget);

    final open = FakeApi([order(OrderStatus.confirmed)]);
    await pump(t, open);
    await openCard(t, 'o1');
    await t.pumpAndSettle();
    expect(open.calls.where((c) => c.startsWith('feedback')), isEmpty);
  });
}
