import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/disputes/dispute_cases_api.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/shell/shell_layout.dart';
import 'package:zangar_control/support/support_sla_api.dart';
import 'package:zangar_control/ui/queue_screen.dart';
import 'package:zangar_control/ui/support_queue_screen.dart';

import 'support/shot.dart';
import 'support_orders_actions_test.dart' show FakeSla, SlaSupport;
import 'ui_test.dart' show FakeApi;

/// Captures of the V3.1 disputes and support screens (Figma 127:245697 … 127:249290) on the console's content area:
/// 1440x900 less the sidebar and the top bar, and a phone.
const _desk = Size(1184, 836);
const _phone = Size(390, 844);
final _at = DateTime(2026, 12, 22, 14);

const _rows = [
  ('d1', 'Z-100065', 'quality', 'Ремонт смесителя на кухне', 'Мастерская «Дом в порядке»', 2, 48, 24000),
  ('d2', 'Z-100058', 'price', 'Установка водонагревателя', 'ТОО «Тепло»', 1, 26, 38000),
  ('d3', 'Z-100071', 'no_show', 'Генеральная уборка', 'Чисто Дом', 0, 19, 18000),
  ('d4', 'Z-100049', 'damage', 'Сборка шкафа', 'Мебель Сервис', 4, 7, 15000),
];

class _Cases implements DisputeCasesApi {
  var decided = <String>{};

  DisputeCaseRow _row((String, String, String, String, String, int, int, int) r, String status) => (
    id: r.$1,
    bookingId: 'b${r.$1}',
    orderNumber: r.$2,
    serviceTitle: r.$4,
    partnerName: r.$5,
    specialistName: 'Нуржан',
    reason: r.$3,
    status: status,
    descriptionPreview: 'Смеситель подтекает после работы, мастер обещал вернуться и не пришёл.',
    createdAt: _at,
    resolvedAt: status == 'open' ? null : _at,
    ageHours: r.$7,
    messages: 1,
    photos: r.$6,
    priceType: 'fixed',
    priceFrom: r.$8,
    currency: 'KZT',
  );

  @override
  Future<DisputeCasePage> page({
    String? status,
    String? reason,
    String? partnerId,
    String q = '',
    DateTime? from,
    DateTime? to,
    bool oldestFirst = false,
    int limit = 20,
    int offset = 0,
  }) async {
    final rows = [
      for (final r in _rows)
        if (!decided.contains(r.$1)) _row(r, status ?? 'open'),
    ];
    return (total: rows.length, counts: (open: rows.length, resolved: 13, rejected: 3, cancelled: 1), items: rows);
  }

  @override
  Future<DisputeCaseDetail> detail(String id) async {
    final r = _rows.firstWhere((x) => x.$1 == id);
    return (
      id: id,
      bookingId: 'b$id',
      orderNumber: r.$2,
      serviceTitle: r.$4,
      partnerName: r.$5,
      specialistName: 'Нуржан',
      clientSubject: 'opaque',
      reason: r.$3,
      description: 'Смеситель подтекает после работы, мастер обещал вернуться и не пришёл.',
      status: decided.contains(id) ? 'resolved' : 'open',
      resolution: decided.contains(id) ? 'Решение оператора' : null,
      resolvedByName: null,
      createdAt: _at,
      resolvedAt: decided.contains(id) ? _at : null,
      orderStatus: 'completed',
      priceType: 'fixed',
      priceFrom: r.$8,
      currency: 'KZT',
      slot: _at,
      payment: (
        intentId: 'p',
        status: 'succeeded',
        amountTenge: r.$8,
        refundedTenge: 0,
        refundableTenge: r.$8,
        currency: 'KZT',
        mode: null,
      ),
      messages: 1,
      evidence: [
        (
          photoId: 'f1',
          messageId: 'm1',
          authorRole: 'consumer',
          contentType: 'image/jpeg',
          sizeBytes: 2048,
          createdAt: _at,
        ),
        (photoId: 'f2', messageId: 'm2', authorRole: 'pro', contentType: 'image/jpeg', sizeBytes: 4096, createdAt: _at),
      ],
      clientDisputes: 1,
      partnerDisputes: 3,
      openedBy: 'consumer',
    );
  }

  @override
  Future<DisputeDecisionResult> decide(
    String id, {
    required String idempotencyKey,
    required String outcome,
    required String resolution,
    int? refundTenge,
    String? orderAction,
    int? amountTenge,
  }) async {
    decided.add(id);
    return (dispute: await detail(id), refundedTenge: refundTenge ?? 0, returnRequestedTenge: 0, replayed: false);
  }

  @override
  Future<String> exportCsv({String? status, String? reason, String q = '', DateTime? from, DateTime? to}) async => '';
}

class _Sla extends FakeSla {
  @override
  Future<SupportQueuePage> queue({
    String? status,
    String? priority,
    String? assignee,
    bool? overdue,
    String query = '',
    int limit = 20,
    int offset = 0,
  }) async {
    SupportQueueItem row(String id, String order, String category, String pr, String message, int left, String? name) =>
        SupportQueueItem(
          id: id,
          category: category,
          priority: pr,
          status: 'open',
          message: message,
          orderNumber: order,
          assigneeSubject: name == null ? null : 'op1',
          assigneeName: name,
          createdAt: _at,
          dueAt: _at,
          overdue: left < 0,
          minutesLeft: left,
        );
    final items = [
      row('q1', 'Z-100065', 'payment', 'high', 'Списали деньги дважды, верните лишнее', -90, null),
      row('q2', 'Z-100058', 'order', 'medium', 'Мастер не отвечает на сообщения', 40, 'Мадина К.'),
      row('q3', 'Z-100071', 'other', 'low', 'Как перенести визит на другой день?', 600, null),
    ];
    return (total: 3, counts: (open: 3, answered: 4, overdue: 1, unassigned: 2, mine: 1), items: items);
  }
}

List<ThreadMessage> _thread() => [
  ThreadMessage(id: 'm1', authorRole: 'consumer', body: 'После ремонта под мойкой снова вода.', createdAt: _at),
  ThreadMessage(id: 'm2', authorRole: 'pro', body: 'Готов приехать и переделать соединение в пятницу.', createdAt: _at),
];

Widget _queue() => ShellTitle(
  child: Scaffold(
    body: QueueScreen(api: FakeApi([])..thread = _thread(), cases: _Cases()),
  ),
);
Widget _support() => ShellTitle(
  child: Scaffold(body: SupportQueueScreen(api: SlaSupport(_Sla()))),
);

Future<void> _tap(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f.first);
  await t.pumpAndSettle();
  await t.tap(f.first);
  await t.pumpAndSettle();
}

void main() {
  final shots = <String, (Widget Function(), Size, Future<void> Function(WidgetTester)?)>{
    'disputes': (_queue, _desk, null),
    'confirm': (
      _queue,
      _desk,
      (t) async {
        if (find.byKey(const Key('resolution')).evaluate().isEmpty) await _tap(t, 'dispute-d1');
        await t.enterText(find.byKey(const Key('resolution')), 'Мастер переделает соединение.');
        await _tap(t, 'decide');
      },
    ),
    'resolved_next': (
      _queue,
      _desk,
      (t) async {
        if (find.byKey(const Key('resolution')).evaluate().isEmpty) await _tap(t, 'dispute-d1');
        await t.enterText(find.byKey(const Key('resolution')), 'Мастер переделает соединение.');
        await _tap(t, 'decide');
        await _tap(t, 'decide-confirm');
      },
    ),
    'closed': (
      _queue,
      _desk,
      (t) async {
        await _tap(t, 'seg-menu');
        await t.tap(find.byKey(const Key('seg-resolved')).last);
        await t.pumpAndSettle();
      },
    ),
    'support': (_support, _desk, null),
    'phone_disputes': (_queue, _phone, null),
    'phone_detail': (_queue, _phone, (t) async => _tap(t, 'dispute-d1')),
    'phone_support': (_support, _phone, null),
  };
  for (final entry in shots.entries) {
    final (screen, size, act) = entry.value;
    for (final mode in [ThemeMode.light, if (entry.key == 'disputes') ThemeMode.dark]) {
      final name = '${entry.key}${mode == ThemeMode.dark ? '_dark' : ''}';
      testWidgets('v31 capture $name', skip: !shotsEnabled, (t) async {
        await captureScreen(
          t,
          name,
          screen(),
          logical: size,
          mode: mode,
          settle: (t) async {
            await t.pumpAndSettle();
            if (act != null) await act(t);
          },
        );
      });
    }
  }
}
