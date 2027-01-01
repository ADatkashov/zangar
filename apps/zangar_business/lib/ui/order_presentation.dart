import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'price_format.dart';
import 'strings.dart';

ZStatusKind kindOf(OrderStatus s) => switch (s) {
  OrderStatus.pending => ZStatusKind.pending,
  OrderStatus.confirmed ||
  OrderStatus.assigned ||
  OrderStatus.accepted ||
  OrderStatus.enRoute ||
  OrderStatus.arrived => ZStatusKind.confirmed,
  OrderStatus.inProgress => ZStatusKind.confirmed,
  OrderStatus.completed => ZStatusKind.success,
  OrderStatus.declined => ZStatusKind.declined,
  OrderStatus.cancelled => ZStatusKind.danger,
};

/// The server's creation price snapshot, read as the server defines it: a `fixed` price is the amount,
/// `from` is a floor. `negotiable`/`after_diagnostics` have no honest amount to show, and an older server
/// sends nothing - both render as no price line rather than an invented number.
/// Street plus «кв. N» as the references show it; an empty or «-» apartment is omitted.
String orderAddress(Strings s, Order order) {
  final apt = order.apartment.trim();
  return apt.isEmpty || apt == '-' ? order.street : '${order.street}, ${s['aptShort']} $apt';
}

String? priceText(Strings s, Order order) {
  final amount = order.priceFrom;
  if (amount == null) return null;
  return switch (order.priceType) {
    'fixed' => formatPrice(amount),
    'from' => '${s['priceFromPrefix']} ${formatPrice(amount)}',
    _ => null,
  };
}

/// Structured cancellation category (B5): the only cancellation reason the partner side may see.
String? cancelCategoryLabel(Strings s, Order order) {
  final category = order.cancelReasonCategory;
  if (category == null) return null;
  final label = s['cancelCategory_$category'];
  return '${s['cancelCategoryTitle']}: $label';
}

/// Rebuilds [builder] every second until [deadline] passes, so a countdown on screen keeps moving.
class DeadlineTicker extends StatefulWidget {
  const DeadlineTicker({super.key, required this.deadline, required this.builder});
  final DateTime deadline;
  final WidgetBuilder builder;

  @override
  State<DeadlineTicker> createState() => _DeadlineTickerState();
}

class _DeadlineTickerState extends State<DeadlineTicker> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(DeadlineTicker old) {
    super.didUpdateWidget(old);
    if (old.deadline != widget.deadline) _start();
  }

  void _start() {
    _timer?.cancel();
    if (!widget.deadline.isAfter(CityTime.now())) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!widget.deadline.isAfter(CityTime.now())) timer.cancel();
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

/// Countdown to the server decision deadline (B1). Display only: the server auto-declines past
/// the deadline regardless of this label.
class DecisionDeadlineLabel extends StatelessWidget {
  const DecisionDeadlineLabel({super.key, required this.deadline});
  final DateTime deadline;

  @override
  Widget build(BuildContext context) => DeadlineTicker(deadline: deadline, builder: _label);

  Widget _label(BuildContext context) {
    final s = Strings.of(context);
    final remaining = deadline.difference(CityTime.now());
    final expired = remaining.isNegative || remaining == Duration.zero;
    final colors = ZangarColors.of(context);
    final urgent = !expired && remaining <= const Duration(minutes: 5);
    final String text;
    if (expired) {
      text = s['decisionExpired'];
    } else {
      final mm = remaining.inMinutes.toString().padLeft(2, '0');
      final ss = (remaining.inSeconds % 60).toString().padLeft(2, '0');
      text = '${s['decisionRemaining']} $mm:$ss';
    }
    return Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: expired || urgent ? colors.danger : colors.muted,
      ),
    );
  }
}

/// Who cancelled the order, as the server's actor role. The consumer's free-text reason is never shown here.
String cancelledByLabel(Strings s, Order order) => switch (order.cancelledBy) {
  'consumer' => s['cancelledByConsumer'],
  'business' => s['cancelledByBusiness'],
  'pro' => s['cancelledByPro'],
  'control' => s['cancelledByControl'],
  _ => s['ntf_cancel'],
};

String actorLabel(Strings s, String role) => switch (role) {
  'consumer' => s['actorConsumer'],
  'business' => s['actorBusiness'],
  'pro' => s['actorPro'],
  'control' => s['actorControl'],
  _ => s['actorSystem'],
};

/// History action names are the server's event actions; unknown ones fall back to the generic wording.
String eventActionLabel(Strings s, String action) => switch (action) {
  'create' => s['ntf_create'],
  'confirm' => s['ntf_confirm'],
  'decline' => s['ntf_decline'],
  'cancel' => s['ntf_cancel'],
  'auto_decline' => s['ntf_auto_decline'],
  'assign' => s['ntf_assign'],
  'accept' => s['ntf_accept'],
  'depart' => s['ntf_depart'],
  'arrive' => s['ntf_arrive'],
  'start' => s['ntf_start'],
  'complete' => s['ntf_complete'],
  'reschedule' => s['ntf_reschedule'],
  'estimate_proposed' => s['ntf_estimate_proposed'],
  'estimate_approved' => s['ntf_estimate_approved'],
  'estimate_rejected' => s['ntf_estimate_rejected'],
  'estimate_withdrawn' => s['ntf_estimate_withdrawn'],
  'review' => s['ntf_review'],
  'completion_confirmed' => s['ntf_completion_confirmed'],
  'dispute_opened' => s['ntf_dispute_opened'],
  'dispute_resolved' || 'dispute_rejected' => s['ntf_dispute_decided'],
  'payment_claimed' => s['ntf_payment_claimed'],
  'payment_confirmed' => s['ntf_payment_confirmed'],
  'payment_rejected' => s['ntf_payment_rejected'],
  'payment_return_requested' => s['ntf_payment_return_requested'],
  'payment_return_sent' => s['ntf_payment_return_sent'],
  'payment_return_rejected' => s['ntf_payment_return_rejected'],
  _ => s['ntf_generic'],
};

/// Ref-29/30 lifecycle titles; other actions keep the shared event labels.
String historyEventTitle(Strings s, OrderEvent e) => switch (e.action) {
  'create' => s['histCreated'],
  'confirm' => s['histAcceptedByCompany'],
  'assign' => s['histMasterAssigned'],
  'estimate_approved' => s['histEstimateAgreed'],
  'complete' => s['histWorkDone'],
  'completion_confirmed' => s['histCompletedTitle'],
  _ => eventActionLabel(s, e.action),
};

String statusLabel(Strings s, OrderStatus st) => switch (st) {
  OrderStatus.pending => s['sPending'],
  OrderStatus.confirmed => s['sConfirmed'],
  OrderStatus.declined => s['sDeclined'],
  OrderStatus.cancelled => s['sCancelled'],
  OrderStatus.assigned => s['sAssigned'],
  OrderStatus.accepted => s['sAccepted'],
  OrderStatus.enRoute => s['sEnRoute'],
  OrderStatus.arrived => s['sArrived'],
  OrderStatus.inProgress => s['sInProgress'],
  OrderStatus.completed => s['sCompleted'],
};
