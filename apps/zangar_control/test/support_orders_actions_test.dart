import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/order_actions/order_actions_api.dart';
import 'package:zangar_control/support/support_sla_api.dart';
import 'package:zangar_control/ui/order_action_dialogs.dart';
import 'package:zangar_control/ui/order_actions_bar.dart';
import 'package:zangar_control/order_actions/order_chat_api.dart';
import 'package:zangar_control/ui/order_communications_tab.dart';
import 'package:zangar_control/ui/support_queue_screen.dart';
import 'package:zangar_control/ui/support_triage.dart';
import 'package:zangar_design/zangar_design.dart';

import 'support_test.dart' as sup show FakeSupport;

SupportQueueItem item({
  String id = 'q1',
  String priority = 'high',
  bool overdue = true,
  String? assignee,
  int minutes = -90,
}) => SupportQueueItem(
  id: id,
  category: 'payment',
  priority: priority,
  status: 'open',
  message: 'Списали деньги дважды',
  createdAt: DateTime(2026, 12, 20, 10),
  dueAt: DateTime(2026, 12, 20, 11),
  overdue: overdue,
  minutesLeft: minutes,
  assigneeSubject: assignee,
  assigneeName: assignee == null ? null : 'Мадина К.',
);

class FakeSla implements SupportSlaApi {
  final calls = <String>[];
  var items = [item()];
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
    calls.add('q:$status:$priority:$assignee:$overdue:$offset');
    return (
      total: items.length,
      counts: (open: 1, answered: 0, overdue: 1, unassigned: 1, mine: 0),
      items: items,
    );
  }

  @override
  Future<SupportSla> sla({int days = 30}) async => (
    total: 5,
    open: 1,
    answered: 4,
    overdue: 1,
    unassignedOpen: 1,
    averageFirstResponseMinutes: 42,
    withinSlaPercent: 80,
    byPriority: [(priority: 'high', slaMinutes: 60, open: 1, overdue: 1)],
  );

  @override
  Future<SupportQueueItem> assign(String id, String? s) async {
    calls.add('assign:$s');
    return item(assignee: s);
  }

  @override
  Future<SupportQueueItem> setPriority(String id, String p) async {
    calls.add('priority:$p');
    return item(priority: p);
  }
}

class SlaSupport extends sup.FakeSupport implements SupportSlaProvider {
  SlaSupport(this.fake);
  final FakeSla fake;
  @override
  SupportSlaApi get sla => fake;
}

class FakeActions implements OrderActionsApi {
  final keys = <String>[];
  var failOnce = false;
  var notes = <String>[];
  @override
  Future<OrderActionResult> cancel(
    String orderId, {
    required String idempotencyKey,
    required String category,
    required String reason,
  }) async {
    keys.add(idempotencyKey);
    if (failOnce) {
      failOnce = false;
      throw const ControlApiException(500, 'http_500');
    }
    return (
      orderId: orderId,
      action: 'cancel',
      status: 'cancelled',
      slotStart: null,
      replayed: false,
    );
  }

  @override
  Future<OrderActionResult> reschedule(
    String orderId, {
    required String idempotencyKey,
    required DateTime slot,
    required String reason,
  }) => throw const ControlApiException(409, 'slot_taken');

  @override
  Future<CommunicationFeed> communications(String orderId) async => (
    items: <CommunicationItem>[
      (
        kind: 'internal_note',
        at: DateTime(2026, 12, 21, 9),
        actorRole: 'control',
        action: 'note',
        text: 'Позвонить клиенту',
      ),
    ],
    truncated: false,
  );

  @override
  Future<CommunicationItem> addNote(String orderId, String body) async {
    notes.add(body);
    return (
      kind: 'internal_note',
      at: DateTime(2026, 12, 21),
      actorRole: 'control',
      action: 'note',
      text: body,
    );
  }
}

ControlAccess access(Set<String> perms) => ControlAccess()
  ..me = (
    subject: 'op1',
    role: 'support',
    bootstrap: false,
    permissions: perms,
  );

Future<void> pump(
  WidgetTester t,
  Widget home, {
  ControlAccess? acc,
  String lang = 'ru',
  bool dark = false,
}) async {
  t.view.physicalSize = const Size(400, 900) * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [Locale(lang)];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  Widget app = MaterialApp(
    theme: zangarLightTheme(),
    darkTheme: zangarDarkTheme(),
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(body: home),
  );
  if (acc != null) app = AccessScope(access: acc, child: app);
  await t.pumpWidget(app);
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'support queue uses the SLA backend: stats, priority, overdue, server filters',
    (t) async {
      final fake = FakeSla();
      await pump(
        t,
        SupportQueueScreen(api: SlaSupport(fake)),
        lang: 'en',
        dark: true,
      );
      // Figma 127:251977: the row says «Overdue»; the figures and the priority sit in the sheet.
      expect(find.descendant(of: find.byKey(const Key('support-q1')), matching: find.text('Overdue')), findsOneWidget);
      expect(find.byKey(const Key('sla-q1')), findsOneWidget);
      await t.tap(find.byKey(const Key('sup-seg-overdue')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('queue-more')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('sup-filters-toggle')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('sla-stats')), findsOneWidget);
      expect(find.text('42 min'), findsOneWidget);
      expect(find.text('80%'), findsOneWidget);
      expect(find.byKey(const Key('support-sla-note')), findsNothing);
      await t.ensureVisible(find.byKey(const Key('sup-pr-low')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('sup-pr-low')));
      await t.pumpAndSettle();
      expect(
        fake.calls.where((c) => c.startsWith('q:')).last,
        'q:null:low:null:true:0',
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'triage: priority change, assign to me, unassign; forbidden hides writes',
    (t) async {
      final fake = FakeSla();
      await pump(
        t,
        SupportTriageCard(item: item(), api: fake),
        acc: access({Perm.disputesResolve}),
      );
      await t.tap(find.byKey(const Key('priority-low')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('assign-me')));
      await t.pumpAndSettle();
      expect(fake.calls, ['priority:low', 'assign:op1']);
      expect(find.byKey(const Key('unassign')), findsOneWidget);
      await t.tap(find.byKey(const Key('unassign')));
      await t.pumpAndSettle();
      expect(fake.calls.last, 'assign:null');
      await pump(
        t,
        SupportTriageCard(item: item(), api: fake),
        acc: access({Perm.ordersRead}),
      );
      expect(find.byKey(const Key('assign-me')), findsNothing);
    },
  );

  testWidgets(
    'cancel dialog: reason validated, same idempotency key on retry',
    (t) async {
      final api = FakeActions()..failOnce = true;
      await pump(
        t,
        OrderActionDialog(
          orderId: 'o1',
          api: api,
          cancel: true,
          current: DateTime(2026, 12, 30),
        ),
      );
      await t.tap(find.byKey(const Key('oa-confirm')));
      await t.pumpAndSettle();
      expect(find.text('Причина: от 5 до 300 символов'), findsOneWidget);
      await t.enterText(find.byKey(const Key('oa-reason')), 'Клиент передумал');
      await t.tap(find.byKey(const Key('oa-confirm')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('oa-error')), findsOneWidget);
      await t.tap(find.byKey(const Key('oa-confirm')));
      await t.pumpAndSettle();
      expect(api.keys.length, 2);
      expect(api.keys[0], api.keys[1]);
      expect(RegExp(r'^[A-Za-z0-9_-]{8,64}$').hasMatch(api.keys[0]), isTrue);
    },
  );

  testWidgets(
    'actions bar: shown for cancellable status with permission only',
    (t) async {
      final api = FakeActions();
      Widget bar(String status) => OrderActionsBar(
        orderId: 'o1',
        status: status,
        slot: DateTime(2026, 12, 30),
        api: api,
        onDone: () {},
      );
      await pump(t, bar('confirmed'), acc: access({Perm.disputesResolve}));
      expect(find.byKey(const Key('order-cancel')), findsOneWidget);
      expect(find.byKey(const Key('order-reschedule')), findsOneWidget);
      await pump(t, bar('arrived'), acc: access({Perm.disputesResolve}));
      expect(find.byKey(const Key('order-cancel')), findsOneWidget);
      expect(find.byKey(const Key('order-reschedule')), findsNothing);
      await pump(t, bar('completed'), acc: access({Perm.disputesResolve}));
      expect(find.byKey(const Key('order-actions')), findsNothing);
      await pump(t, bar('confirmed'), acc: access({Perm.ordersRead}));
      expect(find.byKey(const Key('order-actions')), findsNothing);
    },
  );

  testWidgets(
    'communications: feed, honest no-chat note, notes need write permission, read needs ORDERS_READ',
    (t) async {
      final api = FakeActions();
      await pump(
        t,
        OrderCommunicationsTab(orderId: 'o1', api: api),
        acc: access({Perm.ordersRead, Perm.disputesResolve}),
        lang: 'kk',
        dark: true,
      );
      expect(find.byKey(const Key('comm-no-chat')), findsOneWidget);
      expect(find.textContaining('Позвонить клиенту'), findsOneWidget);
      await t.enterText(find.byKey(const Key('comm-note')), 'Новая заметка');
      await t.tap(find.byKey(const Key('comm-note-add')));
      await t.pumpAndSettle();
      expect(api.notes, ['Новая заметка']);
      await pump(
        t,
        OrderCommunicationsTab(orderId: 'o1', api: api),
        acc: access({Perm.ordersRead}),
      );
      expect(find.byKey(const Key('comm-note')), findsNothing);
      await pump(
        t,
        OrderCommunicationsTab(orderId: 'o1', api: api),
        acc: access({Perm.disputesResolve}),
      );
      expect(find.byKey(const Key('comm-forbidden')), findsOneWidget);
    },
  );

  testWidgets('private chat: only with CHAT_REVIEW, fetched on request, says why when there is no case', (t) async {
    final api = FakeChat();
    await pump(t, OrderCommunicationsTab(orderId: 'o1', api: api), acc: access({Perm.ordersRead}));
    expect(find.byKey(const Key('order-chat-review')), findsNothing);
    await pump(t, OrderCommunicationsTab(orderId: 'o1', api: api), acc: access({Perm.ordersRead, Perm.chatReview}));
    expect(api.reads, 0, reason: 'every read is audited: nothing is fetched by opening the tab');
    await t.tap(find.byKey(const Key('comm-chat-1')));
    await t.pumpAndSettle();
    expect(api.reads, 0);
    api.noCase = true;
    await t.tap(find.byKey(const Key('chat-review-open')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('chat-review-error')), findsOneWidget);
    api.noCase = false;
    await t.tap(find.byKey(const Key('chat-review-open')));
    await t.pumpAndSettle();
    expect(find.text('Подъезд 2'), findsOneWidget);
  });
}

class FakeChat extends FakeActions implements OrderChatReviewApi {
  int reads = 0;
  bool noCase = false;

  @override
  Future<CommunicationFeed> communications(String orderId) async => (
    items: <CommunicationItem>[
      (kind: 'internal_note', at: DateTime(2026, 12, 21, 9), actorRole: 'control', action: 'note', text: 'Позвонить клиенту'),
      (kind: 'support_request', at: DateTime(2026, 12, 21, 10), actorRole: 'consumer', action: 'support', text: 'Мастер не выходит на связь'),
    ],
    truncated: false,
  );

  @override
  Future<OrderChatPage> chat(String orderId, {int? before}) async {
    reads++;
    if (noCase) throw const ControlApiException(403, 'no_case');
    return (
      messages: [(seq: 1, fromClient: true, body: 'Подъезд 2', at: DateTime.utc(2026, 1, 1))],
      hasMore: false,
    );
  }
}
