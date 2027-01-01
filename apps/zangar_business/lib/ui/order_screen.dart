import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'decline_screen.dart';
import 'accept_flow.dart';
import 'accept_sheet.dart';
import 'reschedule_screen.dart';
import 'order_dialogs.dart';
import 'order_dispute.dart';
import 'strings.dart';
import 'order_bottom_bar.dart';
import 'employee_profile_scope.dart';
import 'order_confirmation.dart';
import 'closed_order_body.dart';
import 'estimates_section.dart';
import 'price_format.dart';
import 'work_report_controller.dart';
import '../realtime/live_reload.dart';
import 'order_before_start_view.dart';
import 'order_map_preview.dart';
import 'order_status_view.dart';
import 'specialist_dial.dart';
import 'v31_work_theme.dart';

export 'order_confirmation.dart' show confirmOrderAction;
export 'order_map_preview.dart' show OrderMapBuilder;

/// One order. Every press goes to the server and the screen shows the server's answer; the business never edits a status locally.
class OrderScreen extends StatefulWidget {
  const OrderScreen({super.key, required this.order, required this.api, this.orderMapBuilder, this.declinedAmount = false});

  /// BZ-V3-160: opened from the declined extra's row, with the way to dispute it.
  final bool declinedAmount;
  final Order order;
  final OrdersApi api;

  /// Null in the real app builds a KUNDE Maps view from the stored customer point.
  final OrderMapBuilder? orderMapBuilder;

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> with LiveReload<OrderScreen> {
  late Order _order = widget.order;
  bool _busy = false;
  String? _message;

  /// An action was refused because the order had changed; the fresh one is shown (frame 190).
  bool _conflict = false;
  String? _callMessage;
  Specialist? _executor;
  List<OrderEvent> _events = const [];
  WorkReportController? _work;

  /// The disputes of an order in progress; null until they are read.
  List<OrderDispute>? _disputes;

  /// The price proposals of an order under way; null until they are read.
  List<OrderEstimate>? _estimates;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order, RealtimeTopics.availability, RealtimeTopics.review};

  @override
  String get liveBookingId => _order.id;

  @override
  bool get liveBusy => _busy;

  /// The server's current order replaces the shown one. An order that left the list keeps its last state with a notice.
  @override
  Future<void> liveReload() async {
    final fresh = (await widget.api.list()).where((o) => o.id == _order.id).firstOrNull;
    if (!mounted) return;
    if (_busy) return liveMissed();
    if (fresh == null) {
      setState(() => _message = Strings.of(context)['actionStale']);
      return;
    }
    if (fresh.version < _order.version) return;
    final reassigned = fresh.specialistId != _order.specialistId;
    setState(() {
      if (fresh.status != _order.status) {
        _message = null;
        _conflict = false;
      }
      _replace(fresh);
    });
    if (!reassigned && !(_work?.busy ?? true)) unawaited(_work!.load());
    await _loadExtras();
  }

  /// Another specialist means another card, other event times and another work report.
  void _replace(Order next) {
    if (next.specialistId != _order.specialistId) {
      _executor = null;
      _events = const [];
      _work?.dispose();
      _work = WorkReportController.forOrder(widget.api, next);
    }
    _order = next;
  }

  @override
  void initState() {
    super.initState();
    _loadExtras();
    _work = WorkReportController.forOrder(widget.api, widget.order);
  }

  @override
  void dispose() {
    _work?.dispose();
    super.dispose();
  }

  /// Best-effort enrichment for the master row: the assigned
  /// specialist's own profile, plus event times from the server events.
  /// Every failure keeps the order-only presentation (never blocks the screen).
  Future<void> _loadExtras() async {
    unawaited(_loadDisputes());
    unawaited(_loadEstimates());
    final specialistId = _order.specialistId;
    if (specialistId != null) {
      try {
        final all = await widget.api.specialists();
        if (mounted) {
          for (final person in all) {
            if (person.id == specialistId) setState(() => _executor = person);
          }
        }
      } catch (_) {
        // informational only
      }
    }
    if (isClosedWithoutWork(_order)) return; // the closed body loads its own timeline
    try {
      final events = await widget.api.events(_order.id);
      if (!mounted || events.isEmpty) return;
      setState(() => _events = events);
    } catch (_) {
      // the timeline renders without times
    }
  }

  /// A failed read keeps what is known; with nothing known the way to open a dispute stays, and the server refuses a second one.
  Future<void> _loadDisputes() async {
    if (_order.status != OrderStatus.inProgress) return;
    List<OrderDispute>? disputes;
    try {
      disputes = (await widget.api.feedback(_order.id)).disputes;
    } catch (_) {
      disputes = _disputes ?? const [];
    }
    if (mounted) setState(() => _disputes = disputes);
  }

  /// A failed read keeps what is known; the estimate rows show the failure and offer a retry.
  Future<void> _loadEstimates() async {
    if (!const {OrderStatus.accepted, OrderStatus.enRoute, OrderStatus.arrived, OrderStatus.inProgress}.contains(_order.status)) return;
    List<OrderEstimate> estimates;
    try {
      estimates = await widget.api.estimates(_order.id);
    } catch (_) {
      estimates = _estimates ?? const [];
    }
    if (mounted) setState(() => _estimates = estimates);
  }

  Future<void> _openDeclined() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => OrderScreen(order: _order, api: widget.api, orderMapBuilder: widget.orderMapBuilder, declinedAmount: true)),
    );
    if (mounted) await liveReload();
  }

  /// B2 call-through: the platform connects us without exposing the customer's number.
  /// On DEV the provider is a mock that places no call — the dialog says so honestly.
  Future<void> _callCustomer() async {
    if (_busy) return;
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _callMessage = null;
    });
    try {
      final session = await widget.api.requestCall(_order.id);
      if (!mounted) return;
      setState(() => _busy = false);
      await showCallSession(context, session, key: const Key('call-session-dialog'));
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _callMessage = s['actionFailed'];
        });
      }
    }
  }

  Future<void> _guard(Future<Order> Function() call) async {
    if (_busy) return; // one request at a time: a double tap must not send the action twice
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _message = null;
      _conflict = false;
    });
    try {
      final o = await call();
      if (!mounted) return;
      setState(() {
        _replace(o);
        _busy = false;
      });
      unawaited(_loadExtras());
    } on OrdersApiException catch (e) {
      if (!mounted) return;
      if (e.slotConflict || e.code == 'estimate_required') {
        setState(() {
          _busy = false;
          _message = s[e.slotConflict ? 'slotConflict' : 'estimateRequired'];
        });
        return;
      }
      if (e.invalidState || e.notFound) {
        try {
          final fresh = (await widget.api.list()).where((o) => o.id == _order.id);
          if (!mounted) return;
          if (fresh.isEmpty) {
            Navigator.of(context).pop();
            return;
          }
          setState(() {
            _order = fresh.first;
            _busy = false;
            _conflict = true;
          });
          return;
        } catch (_) {
          // fall through to the generic failure
        }
      }
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = s['actionFailed'];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = s['actionFailed'];
      });
    }
  }

  Future<void> _pick() async {
    if (_busy) return;
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _message = null;
      _conflict = false;
    });
    Specialist? picked;
    try {
      picked = await chooseSpecialist(context, widget.api, _order);
    } catch (_) {
      if (mounted) setState(() => _message = s['actionFailed']);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (mounted && picked != null) {
      final specialistId = picked.id;
      await _guard(() => widget.api.assign(_order.id, specialistId));
    }
  }

  Future<void> _reschedule() async {
    if (_busy) return;
    final choice = await pickSlot(context, widget.api, _order);
    if (!mounted || choice == null) return;
    await _guard(() => widget.api.reschedule(_order.id, choice.slot, choice.reason));
  }

  /// BZ-V3-040: accept and, in the same sheet, pick the master.
  Future<void> _confirm() async {
    if (_busy) return;
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _message = null;
      _conflict = false;
    });
    final flow = await showAcceptSheet(context, widget.api, _order);
    if (!mounted) return;
    setState(() => _busy = false);
    final stale = flow.stale;
    if (stale != null) return _guard(() async => throw stale);
    final accepted = flow.accepted;
    if (accepted == null) return;
    setState(() => _replace(accepted));
    unawaited(_loadExtras());
    final unassigned = accepted.specialistId == null;
    announceAccepted(messenger, s, accepted, actionLabel: unassigned ? s['assign'] : null, onAction: () {
      if (mounted) unawaited(_pick());
    });
  }

  Future<void> _decline() async {
    final choice = await showDeclineScreen(context, _order);
    if (choice == null || !mounted) return;
    await _guard(() => widget.api.act(_order.id, OrderAction.decline, declineReason: choice.reason, declineComment: choice.comment));
  }

  Future<void> _cancel() async {
    if (!await confirmOrderAction(context, OrderAction.cancel) || !mounted) return;
    await _guard(() => widget.api.act(_order.id, OrderAction.cancel));
  }

  VoidCallback? _openProfile() {
    final scope = EmployeeProfileScope.of(context);
    final specialist = _executor;
    if (scope == null || specialist == null) return null;
    return () => scope.open(context, widget.api, specialist);
  }

  /// V3.1 layout for an accepted order that the specialist has not started on yet.
  Widget _beforeStart() {
    final assigned = _events.where((e) => e.action == 'assign').lastOrNull?.at;
    final phone = _executor?.phone;
    final dial = phone == null || phone.isEmpty ? null : () => dialSpecialist(phone);
    return V31WorkTheme(
      child: OrderBeforeStartView(
        order: _order,
        api: widget.api,
        busy: _busy,
        assignedAt: assigned,
        message: _message,
        conflict: _conflict,
        callMessage: _callMessage,
        onCall: _callCustomer,
        onSpecialist: _openProfile() ?? dial,
        onCallSpecialist: dial,
        onAssign: _pick,
        onReschedule: _reschedule,
        onCancel: _cancel,
        work: _work,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_order.status == OrderStatus.confirmed || _order.status == OrderStatus.assigned) return _beforeStart();
    final phone = _executor?.phone;
    final dial = phone == null || phone.isEmpty ? null : () => dialSpecialist(phone);
    final estimates = _estimates;
    // With a declined extra the way to dispute is on its own view (BZ-V3-160); otherwise it stays on this screen.
    final offerDispute = widget.declinedAmount || (estimates != null && declinedExtra(_order, estimates) == null);
    final agreed = estimates == null ? null : agreedTenge(_order, estimates);
    return V31WorkTheme(
      child: OrderStatusView(
        order: _order,
        api: widget.api,
        busy: _busy,
        events: _events,
        work: _work,
        specialist: _executor,
        onSpecialist: _openProfile() ?? dial,
        onCallSpecialist: dial,
        onCall: _callCustomer,
        callMessage: _callMessage,
        onReschedule: _reschedule,
        orderMapBuilder: widget.orderMapBuilder,
        message: _message,
        conflict: _conflict,
        dispute: openDisputeOf(_order, _disputes),
        onEstimatesChanged: liveReload,
        estimates: estimates,
        declinedView: widget.declinedAmount,
        onDeclined: _openDeclined,
        footer: OrderBottomBar(
          order: _order,
          api: widget.api,
          busy: _busy,
          guard: _guard,
          onConfirm: _confirm,
          onDecline: _decline,
          onCancel: _cancel,
          onReschedule: _reschedule,
          onAssign: _pick,
          disputes: _disputes,
          onDisputeChanged: liveReload,
          offerDispute: offerDispute,
          completeLabel: widget.declinedAmount && agreed != null ? Strings.of(context)['completeFor'].replaceAll('{amount}', formatPrice(agreed)) : null,
        ),
      ),
    );
  }
}
