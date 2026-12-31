import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'order_presentation.dart';
import 'order_v31.dart';
import 'specialist_picker.dart';
import 'strings.dart';

/// Where «accept and assign» is (BZ-V3-040, 042, 045, 046).
enum AcceptStage { choosing, sending, assignFailed, expired }

/// Accepts a request and, when a master was picked, assigns them right after. Both steps go to the server; the flow
/// keeps what the server answered, so it survives the sheet being closed.
class AcceptFlow extends ChangeNotifier {
  AcceptFlow(this.api, this.order);
  final OrdersApi api;
  final Order order;

  AcceptStage stage = AcceptStage.choosing;

  /// The server's order once it was accepted (assigned or not).
  Order? accepted;

  /// The refusal that means the request moved on; the caller reloads it.
  OrdersApiException? stale;

  /// Heading and explanation of the last refusal.
  (String, String)? notice;

  /// The master the server refused; the sheet offers somebody else.
  String? refusedId;

  Future<void> submit(BuildContext context, Specialist? person) async {
    if (stage == AcceptStage.sending) return;
    final s = Strings.of(context);
    final navigator = Navigator.of(context);
    final before = stage;
    _set(AcceptStage.sending);
    var current = accepted;
    if (current == null) {
      try {
        current = accepted = await api.act(order.id, OrderAction.confirm);
        ZHaptics.success();
      } on OrdersApiException catch (e) {
        if (e.invalidState || e.notFound) {
          final deadline = order.decisionDeadline;
          if (deadline != null && !deadline.isAfter(CityTime.now())) return _set(AcceptStage.expired);
          stale = e;
          stage = before;
          return navigator.pop();
        }
        notice = (s[e.slotConflict ? 'slotConflict' : 'actionFailed'], s['acceptRetry']);
        return _set(before);
      } catch (_) {
        notice = (s['actionFailed'], s['acceptRetry']);
        return _set(before);
      }
    }
    if (person != null) {
      try {
        accepted = await api.assign(order.id, person.id);
      } catch (e) {
        final conflict = e is OrdersApiException && e.slotConflict;
        refusedId = person.id;
        notice = (conflict ? s['assignBusy'].replaceAll('{name}', person.name) : s['assignFailed'], s['assignRetry']);
        return _set(AcceptStage.assignFailed);
      }
    }
    navigator.pop();
  }

  void _set(AcceptStage next) {
    stage = next;
    notifyListeners();
  }
}

/// Opens the sheet over the request. Returns the finished flow; [AcceptFlow.accepted] is null when nothing was taken.
Future<AcceptFlow> showAcceptSheet(BuildContext context, OrdersApi api, Order order) async {
  final flow = AcceptFlow(api, order);
  List<Specialist> people;
  try {
    people = await api.specialists();
  } catch (_) {
    people = const []; // accepting without a master stays possible
  }
  if (context.mounted) await pickSpecialist(context, people, order: order, api: api, flow: flow);
  return flow;
}

/// BZ-V3-043/044: says what happened, with the one next step that exists from here.
void announceAccepted(ScaffoldMessengerState messenger, Strings s, Order order, {String? actionLabel, VoidCallback? onAction}) {
  final name = order.specialistName;
  messenger.showSnackBar(
    SnackBar(
      key: const Key('accept-result'),
      behavior: SnackBarBehavior.floating,
      content: Text(order.specialistId == null ? s['acceptedNoMaster'] : s['acceptedWithMaster'].replaceAll('{name}', name ?? '')),
      action: actionLabel == null || onAction == null ? null : SnackBarAction(label: actionLabel, onPressed: onAction),
    ),
  );
}

/// The top of the sheet for an accept flow: what is being decided, the time left and the last refusal.
class AcceptHeader extends StatelessWidget {
  const AcceptHeader({super.key, required this.flow, required this.onClose});
  final AcceptFlow flow;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final order = flow.order;
    final (title, subtitle) = switch (flow.stage) {
      AcceptStage.assignFailed => (s['acceptedUnassignedTitle'], s['acceptedUnassignedBody']),
      AcceptStage.expired => (s['decisionExpiredTitle'], _facts(s, price: false)),
      _ => (order.serviceTitle, _facts(s, price: true)),
    };
    final notice = flow.stage == AcceptStage.expired ? (s['requestClosedTitle'], s['requestClosedBody']) : flow.notice;
    final expired = flow.stage == AcceptStage.expired;
    final deadline = order.decisionDeadline;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(header: true, child: Text(title, key: const Key('confirm-sheet-title'), style: ZV31Text.title.copyWith(color: z.ink))),
            const SizedBox(height: 2),
            Text(subtitle, style: ZV31Text.body.copyWith(color: z.inkMuted)),
          ]),
        ),
        const SizedBox(width: ZSpace.xs),
        IconButton(
          key: const Key('pick-cancel'),
          tooltip: s['close'],
          onPressed: onClose,
          style: IconButton.styleFrom(backgroundColor: z.surfaceAlt, fixedSize: const Size(48, 48)),
          icon: Icon(Icons.close, color: z.ink),
        ),
      ]),
      if (deadline != null && (flow.stage == AcceptStage.choosing || flow.stage == AcceptStage.sending)) ...[
        const SizedBox(height: ZSpace.xs),
        DeadlineTicker(
          deadline: deadline,
          builder: (_) {
            final left = deadline.difference(CityTime.now());
            return ZStatusBadge(
              kind: ZStatusKind.danger,
              label: left.inSeconds <= 0 ? s['decisionExpired'] : s['decisionLeft'].replaceAll('{n}', '${(left.inSeconds / 60).ceil()}'),
            );
          },
        ),
      ],
      if (notice != null) ...[
        const SizedBox(height: ZSpace.sm),
        Semantics(
          liveRegion: true,
          child: Container(
            key: const Key('accept-notice'),
            width: double.infinity,
            padding: const EdgeInsets.all(ZSpace.md),
            decoration: BoxDecoration(color: expired ? z.dangerBg : z.warningBg, borderRadius: BorderRadius.circular(z.radiusThumb)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(expired ? Icons.schedule : Icons.warning_amber_rounded, size: 20, color: expired ? z.dangerFg : z.warningFg),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(notice.$1, style: ZV31Text.captionStrong.copyWith(color: expired ? z.dangerFg : z.warningFg)),
                  Text(notice.$2, style: ZV31Text.caption.copyWith(color: expired ? z.dangerFg : z.warningFg)),
                ]),
              ),
            ]),
          ),
        ),
      ],
    ]);
  }

  String _facts(Strings s, {required bool price}) {
    final order = flow.order;
    return [
      if (price) ?priceText(s, order),
      formatSlotRange(s, order.slot, order.slotMinutes),
      if (order.street.trim().isNotEmpty) orderAddress(s, order),
      if (!price) ?order.customerName,
    ].join(' · ');
  }
}

/// The pinned actions of the sheet for an accept flow.
class AcceptActions extends StatelessWidget {
  const AcceptActions({super.key, required this.flow, required this.selected});
  final AcceptFlow flow;
  final Specialist? selected;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final sending = flow.stage == AcceptStage.sending;
    final failed = flow.stage == AcceptStage.assignFailed;
    if (flow.stage == AcceptStage.expired) {
      return FilledButton(key: const Key('accept-expired-ok'), onPressed: () => Navigator.pop(context), child: Text(s['gotIt']));
    }
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      FilledButton(
        key: const Key('pick-confirm'),
        style: sending ? orderSendingStyle(ZV31.of(context)) : null,
        onPressed: sending || selected == null ? null : () => flow.submit(context, selected),
        child: sending
            ? Row(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: ZV31.of(context).onPrimary)),
                const SizedBox(width: ZSpace.sm),
                Flexible(child: Text(s['accepting'])),
              ])
            : Text(s[failed ? 'assign' : 'acceptAndAssign'], textAlign: TextAlign.center),
      ),
      if (!sending) ...[
        const SizedBox(height: 4),
        TextButton(
          key: Key(failed ? 'accept-later' : 'accept-without'),
          onPressed: failed ? () => Navigator.pop(context) : () => flow.submit(context, null),
          child: Text(s[failed ? 'later' : 'acceptWithoutMaster'], textAlign: TextAlign.center),
        ),
      ],
    ]);
  }
}
