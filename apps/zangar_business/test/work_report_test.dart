import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/app.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/orders/work_report.dart';
import 'package:zangar_business/ui/estimate_detail_screen.dart';
import 'package:zangar_business/ui/localization/work_report.dart';
import 'package:zangar_business/ui/order_screen.dart';

import 'order_fixtures.dart';

/// In-memory stand-in for the server's stage/comment/revision rules.
class WorkFake extends FakeApi implements WorkReportApi {
  WorkFake(super.orders);
  List<WorkStage> _stages = [];
  set stages(List<WorkStage> v) => _stages = List.of(v);
  List<WorkStage> get stages => _stages;
  MasterNote? note;
  int? failStatus;
  final revisions = <Map<String, Object?>>[];

  void _maybeFail() {
    if (failStatus != null) throw OrdersApiException(failStatus!, 'x');
  }

  @override
  Future<WorkReport> report(String orderId) async => WorkReport(stages: List.of(stages), note: note);

  @override
  Future<WorkStage> addStage(String orderId, String title, {String? idempotencyKey}) async {
    _maybeFail();
    final s = WorkStage(id: 's${stages.length + 1}', position: stages.length + 1, title: title, status: StageStatus.pending);
    stages.add(s);
    return s;
  }

  @override
  Future<WorkStage> moveStage(String orderId, String stageId, StageStatus to) async {
    _maybeFail();
    final i = stages.indexWhere((s) => s.id == stageId);
    final old = stages[i];
    return stages[i] = WorkStage(id: old.id, position: old.position, title: old.title, status: to, doneAt: to == StageStatus.done ? DateTime(2026, 12, 8, 15, 20) : null);
  }

  @override
  Future<MasterNote> setComment(String orderId, String comment) async {
    _maybeFail();
    return note = MasterNote(comment: comment, byBusiness: true);
  }

  @override
  Future<void> proposeEstimate(String orderId, {required bool extra, required String title, required int amountTenge, String? note, required List<EstimateDraftLine> lines}) async {
    _maybeFail();
    calls.add('propose:$orderId');
  }

  @override
  Future<void> reviseEstimate(String orderId, String estimateId, {required String title, required int amountTenge, String? note, required List<EstimateDraftLine> lines}) async {
    _maybeFail();
    revisions.add({'id': estimateId, 'amount': amountTenge, 'lines': lines.length, 'note': note});
  }
}

Order _order(OrderStatus s) => Order(
  id: 'o1', status: s, serviceTitle: 'Замена смесителя', slot: DateTime(2026, 12, 8, 15), slotMinutes: 120, street: 'Алматы, ул. Абая, 150', apartment: '32',
  version: 2, serviceId: 's1', specialistId: 'sp1', specialistName: 'Ерлан', orderNumber: 'HS-45829', priceType: 'fixed', priceFrom: 18000, currency: 'KZT',
);

Future<void> host(WidgetTester t, Widget home, {String lang = 'ru', ThemeMode mode = ThemeMode.light}) async {
  t.view.physicalSize = const Size(800, 2800);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: Locale(lang),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: businessLightTheme(),
    darkTheme: businessDarkTheme(),
    themeMode: mode,
    home: home,
  ));
  await t.pumpAndSettle();
}

/// BZ-V3-035: the stages and the comment are behind their row.
Future<void> openWork(WidgetTester t) async {
  await t.ensureVisible(find.byKey(const Key('order-work-open')));
  await t.tap(find.byKey(const Key('order-work-open')));
  await t.pumpAndSettle();
}

final _est = OrderEstimate(
  id: 'e1', extra: false, title: 'Замена смесителя', amountTenge: 18000, status: EstimateStatus.proposed, createdAt: DateTime(2026, 12, 8, 14, 32),
  lines: const [
    EstimateLine(id: 'l1', kind: 'service', title: 'Замена смесителя', qty: 1, unit: 'усл', unitPriceTenge: 12000, lineTotalTenge: 12000, position: 0),
    EstimateLine(id: 'l2', kind: 'material', title: 'Смеситель', qty: 1, unit: 'шт', unitPriceTenge: 6000, lineTotalTenge: 6000, position: 1),
  ],
);

void main() {
  testWidgets('stages render with the done count and move forward through the server', (t) async {
    final api = WorkFake([_order(OrderStatus.inProgress)])
      ..stages = const [
        WorkStage(id: 's1', position: 1, title: 'Выезд на адрес', status: StageStatus.done),
        WorkStage(id: 's2', position: 2, title: 'Выполнение работ', status: StageStatus.inProgress),
        WorkStage(id: 's3', position: 3, title: 'Фотоотчёт', status: StageStatus.pending),
      ];
    await host(t, OrderScreen(order: _order(OrderStatus.inProgress), api: api));
    await openWork(t);
    expect(find.text('Этапы работ'), findsOneWidget);
    expect(find.text('1 из 3'), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('stage-action-s2')));
    await t.pump();
    await t.tap(find.byKey(const Key('stage-action-s2')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('work-stages-count')));
    await t.pump();
    expect(find.text('2 из 3'), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('stage-action-s3')));
    await t.pump();
    await t.tap(find.byKey(const Key('stage-action-s3')));
    await t.pumpAndSettle();
    expect(api.stages[2].status, StageStatus.inProgress);
    expect(find.byKey(const Key('stage-action-s1')), findsNothing); // a finished stage has no action
  });

  testWidgets('a stage and the master comment can be written while the order is executed', (t) async {
    final api = WorkFake([_order(OrderStatus.arrived)]);
    await host(t, OrderScreen(order: _order(OrderStatus.arrived), api: api));
    await openWork(t);
    expect(find.byKey(const Key('work-stages-empty')), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('work-stage-add')));
    await t.pump();
    await t.tap(find.byKey(const Key('work-stage-add')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('work-stage-field')), 'Диагностика');
    await t.tap(find.byKey(const Key('work-stage-save')));
    await t.pumpAndSettle();
    expect(api.stages.single.title, 'Диагностика');
    await t.scrollUntilVisible(find.byKey(const Key('master-comment-card')), 200);
    await t.tap(find.byKey(const Key('master-comment-edit')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('master-comment-field')), 'Замена смесителя, проверка герметичности.');
    await t.tap(find.byKey(const Key('master-comment-save')));
    await t.pumpAndSettle();
    expect(api.note?.comment, 'Замена смесителя, проверка герметичности.');
    expect(find.text('Замена смесителя, проверка герметичности.'), findsOneWidget);
    expect(find.text('Оставлен компанией'), findsOneWidget);
  });

  testWidgets('a completed order shows only what exists and offers no edits', (t) async {
    final api = WorkFake([_order(OrderStatus.completed)])
      ..stages = const [WorkStage(id: 's1', position: 1, title: 'Выезд на адрес', status: StageStatus.done)]
      ..note = const MasterNote(comment: 'Всё готово', byBusiness: false);
    await host(t, OrderScreen(order: _order(OrderStatus.completed), api: api));
    await openWork(t);
    expect(find.text('Выезд на адрес'), findsOneWidget);
    expect(find.byKey(const Key('work-stage-add')), findsNothing);
    await t.scrollUntilVisible(find.byKey(const Key('master-comment-card')), 300);
    expect(find.text('Всё готово'), findsOneWidget);
    expect(t.widget<InkWell>(find.byKey(const Key('master-comment-edit'))).onTap, isNull);
  });

  testWidgets('an empty report on a completed order hides both blocks (no invented content)', (t) async {
    final api = WorkFake([_order(OrderStatus.completed)]);
    await host(t, OrderScreen(order: _order(OrderStatus.completed), api: api));
    expect(find.byKey(const Key('order-work-open')), findsNothing);
    expect(find.byKey(const Key('work-stages-card')), findsNothing);
    expect(find.byKey(const Key('master-comment-card')), findsNothing);
  });

  testWidgets('a refused write (403) shows a localised message and keeps the list', (t) async {
    final api = WorkFake([_order(OrderStatus.inProgress)])
      ..failStatus = 403
      ..stages = const [WorkStage(id: 's1', position: 1, title: 'Диагностика', status: StageStatus.pending)];
    await host(t, OrderScreen(order: _order(OrderStatus.inProgress), api: api), lang: 'en');
    await openWork(t);
    await t.ensureVisible(find.byKey(const Key('stage-action-s1')));
    await t.pump();
    await t.tap(find.byKey(const Key('stage-action-s1')));
    await t.pumpAndSettle();
    expect(find.text('Your role does not allow this action'), findsOneWidget);
    expect(find.text('Diagnostics'), findsNothing);
    expect(find.text('Диагностика'), findsOneWidget);
  });

  testWidgets('an order without the report contract (older fake) simply has no stage blocks', (t) async {
    final api = FakeApi([_order(OrderStatus.inProgress)]);
    await host(t, OrderScreen(order: _order(OrderStatus.inProgress), api: api));
    expect(find.byKey(const Key('work-stages-card')), findsNothing);
  });

  testWidgets('estimate edit: button only for an open estimate, totals are recomputed, the revision is sent', (t) async {
    final api = WorkFake([_order(OrderStatus.inProgress)])..estimateData = [_est];
    await host(t, EstimateDetailScreen(api: api, order: _order(OrderStatus.inProgress), estimate: _est));
    await t.scrollUntilVisible(find.byKey(const Key('estimate-edit')), 200);
    await t.tap(find.byKey(const Key('estimate-edit')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('estimate-edit-total')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('estimate-edit-total')), matching: find.textContaining('18')), findsOneWidget);
    await t.enterText(find.byKey(const Key('edit-line-price-1')), '9000');
    await t.pump();
    expect(find.descendant(of: find.byKey(const Key('estimate-edit-total')), matching: find.textContaining('21')), findsOneWidget);
    await t.enterText(find.byKey(const Key('edit-line-title-1')), '');
    FocusManager.instance.primaryFocus?.unfocus(); // a selection handle must not take the scroll
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('estimate-edit-save')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('estimate-edit-save')));
    await t.pump();
    expect(find.byKey(const Key('estimate-edit-error')), findsOneWidget); // empty title: nothing sent
    expect(api.revisions, isEmpty);
    await t.enterText(find.byKey(const Key('edit-line-title-1')), 'Смеситель Grohe');
    await t.tap(find.byKey(const Key('estimate-edit-save')));
    await t.pumpAndSettle();
    expect(api.revisions.single['amount'], 21000);
    expect(api.revisions.single['lines'], 2);
    expect(find.byKey(const Key('estimate-edit-save')), findsNothing); // back on the detail screen
  });

  testWidgets('estimate edit is hidden once the customer decided or the order is not in execution', (t) async {
    final approved = OrderEstimate(id: 'e1', extra: false, title: 'x', amountTenge: 1000, status: EstimateStatus.approved);
    final api = WorkFake([_order(OrderStatus.inProgress)])..estimateData = [approved];
    await host(t, EstimateDetailScreen(api: api, order: _order(OrderStatus.inProgress), estimate: approved));
    expect(find.byKey(const Key('estimate-edit')), findsNothing);
    await host(t, EstimateDetailScreen(api: api, order: _order(OrderStatus.completed), estimate: _est));
    expect(find.byKey(const Key('estimate-edit')), findsNothing);
  });

  testWidgets('estimate edit maps a 409 to the stale message and stays on the form', (t) async {
    final api = WorkFake([_order(OrderStatus.inProgress)])
      ..estimateData = [_est]
      ..failStatus = 409;
    await host(t, EstimateDetailScreen(api: api, order: _order(OrderStatus.inProgress), estimate: _est));
    await t.scrollUntilVisible(find.byKey(const Key('estimate-edit')), 200);
    await t.tap(find.byKey(const Key('estimate-edit')));
    await t.pumpAndSettle();
    await t.drag(find.byKey(const Key('estimate-edit-form')), const Offset(0, -900));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('estimate-edit-save')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('estimate-edit-error')), findsOneWidget);
    expect(find.text('Смета уже согласована, отклонена или отозвана — изменить её нельзя.'), findsOneWidget);
  });

  test('every work-report string exists in RU, KK and EN', () {
    expect(workReportKk.keys.toSet(), workReportRu.keys.toSet());
    expect(workReportEn.keys.toSet(), workReportRu.keys.toSet());
    for (final k in workReportRu.keys) {
      expect(workReportKk[k], isNotEmpty);
      expect(workReportEn[k], isNotEmpty);
    }
  });

  testWidgets('kk and en render the stage card in dark theme without overflow', (t) async {
    for (final lang in ['kk', 'en']) {
      final api = WorkFake([_order(OrderStatus.inProgress)])
        ..stages = const [
          WorkStage(id: 's1', position: 1, title: 'Выезд на адрес', status: StageStatus.done),
          WorkStage(id: 's2', position: 2, title: 'Выполнение работ', status: StageStatus.inProgress),
        ];
      await t.pumpWidget(const SizedBox());
      await host(t, OrderScreen(order: _order(OrderStatus.inProgress), api: api), lang: lang, mode: ThemeMode.dark);
      await openWork(t);
      expect(find.byKey(const Key('work-stages-card')), findsOneWidget);
      expect(t.takeException(), isNull);
    }
  });
}
