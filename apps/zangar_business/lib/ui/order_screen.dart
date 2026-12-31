import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import 'order_work_blocks.dart';
import '../orders/orders_api.dart';
import '../payments/orders_payments.dart';
import 'decline_screen.dart';
import 'estimates_section.dart';
import 'feedback_section.dart';
import 'history_section.dart';
import 'order_accepted_screen.dart';
import 'reschedule_screen.dart';
import 'order_presentation.dart';
import 'specialist_picker.dart';
import 'strings.dart';
import 'order_bottom_bar.dart';
import 'employee_profile_scope.dart';
import 'order_problem_photos.dart';
import 'order_timeline.dart';
import 'order_comment_card.dart';
import 'order_header.dart';
import 'order_specialist_card.dart';
import 'order_confirmation.dart';
import 'closed_order_body.dart';
import 'order_summary_card.dart';
import 'order_inline_photos.dart';
import 'order_payment_section.dart';
import 'work_report_controller.dart';
import '../realtime/live_reload.dart';
import 'master_location_card.dart';
import 'order_before_start_view.dart';
import 'v31_work_theme.dart';

export 'order_confirmation.dart' show confirmOrderAction;
export 'order_summary_card.dart' show OrderMapBuilder;

/// One order. Every press goes to the server and the screen shows the server's answer; the business never edits a status locally.
class OrderScreen extends StatefulWidget {
  const OrderScreen({super.key, required this.order, required this.api, this.orderMapBuilder});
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
  String? _callMessage;
  Specialist? _executor;
  SpecialistStats? _executorStats;
  List<OrderEvent> _events = const [];
  WorkReportController? _work;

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
      if (fresh.status != _order.status) _message = null;
      _order = fresh;
      if (reassigned) {
        _executor = null;
        _executorStats = null;
        _work?.dispose();
        _work = WorkReportController.forOrder(widget.api, fresh);
      }
    });
    if (!reassigned && !(_work?.busy ?? true)) unawaited(_work!.load());
    await _loadExtras();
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

  /// Stages and the master comment can change from acceptance until the work is finished.
  bool get _executing => const {OrderStatus.accepted, OrderStatus.enRoute, OrderStatus.arrived, OrderStatus.inProgress}.contains(_order.status);

  /// Best-effort enrichment for the reference-style header/executor card: the assigned
  /// specialist's own profile fields and stats, plus timeline times from the server events.
  /// Every failure keeps the order-only presentation (never blocks the screen).
  Future<void> _loadExtras() async {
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
      try {
        final stats = await widget.api.specialistStats(specialistId);
        if (mounted) setState(() => _executorStats = stats);
      } catch (_) {
        // informational only
      }
    }
    if (isClosedWithoutWork(_order)) return; // the ref-30 body loads its own timeline
    try {
      final events = await widget.api.events(_order.id);
      if (!mounted || events.isEmpty) return;
      setState(() => _events = events);
    } catch (_) {
      // the timeline renders without times
    }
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
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          key: const Key('call-session-dialog'),
          title: Text(session.customerName ?? s['customer']),
          content: Text('${s['callCustomer']}: ${session.mode} — ${s['callMockNote']}'),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(s['close']))],
        ),
      );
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
    });
    try {
      final o = await call();
      if (!mounted) return;
      setState(() {
        if (o.specialistId != _order.specialistId) {
          _executor = null;
          _executorStats = null;
        }
        _order = o;
        _busy = false;
      });
      unawaited(_loadExtras());
    } on OrdersApiException catch (e) {
      if (!mounted) return;
      if (e.slotConflict) {
        setState(() {
          _busy = false;
          _message = s['slotConflict'];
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
            _message = s['actionStale'];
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
    });
    Specialist? picked;
    try {
      final specialists = await widget.api.specialists();
      if (!mounted) return;
      picked = await pickSpecialist(
        context,
        specialists,
        assignedId: _order.specialistId,
        api: widget.api,
        slot: _order.slot,
        order: _order,
      );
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

  Future<void> _confirm() async {
    if (!await confirmOrderAction(context, OrderAction.confirm, order: _order) || !mounted) return;
    await _guard(() => widget.api.act(_order.id, OrderAction.confirm));
    // Ref 20: a successful confirm lands on the accepted screen (assign / to order).
    if (!mounted || _message != null || _order.status != OrderStatus.confirmed) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => OrderAcceptedScreen(order: _order, onAssign: _pick, onCall: _callCustomer)),
    );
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

  final _mapKey = GlobalKey();

  Widget _photos(BuildContext context) => OrderInlinePhotos(key: ValueKey('photos-${_order.id}'), api: widget.api, order: _order);

  Widget _problemPhotos() => OrderProblemPhotos(key: ValueKey('problem-${_order.id}'), api: widget.api, order: _order);

  List<Widget> _comment() => [
    if (_order.note != null && _order.note!.trim().isNotEmpty) ...[const SizedBox(height: ZSpace.md), OrderCommentCard(note: _order.note!)],
  ];

  Widget _summary({bool heading = true}) => OrderSummaryCard(
    order: _order,
    mapKey: _mapKey,
    busy: _busy,
    onCall: _callCustomer,
    callMessage: _callMessage,
    orderMapBuilder: widget.orderMapBuilder,
    showHeading: heading,
    compact: _executing,
  );

  VoidCallback? _openProfile() {
    final scope = EmployeeProfileScope.of(context);
    final specialist = _executor;
    if (scope == null || specialist == null) return null;
    return () => scope.open(context, widget.api, specialist);
  }

  Widget _specialist() => OrderSpecialistCard(
    order: _order,
    specialist: _executor,
    stats: _executorStats,
    busy: _busy,
    onCall: () => dialSpecialist(_executor?.phone),
    onOpen: _openProfile(),
  );

  /// V3.1 layout for an accepted order that the specialist has not started on yet.
  Widget _beforeStart() {
    final assigned = _events.where((e) => e.action == 'assign').lastOrNull?.at;
    final phone = _executor?.phone;
    return V31WorkTheme(
      child: OrderBeforeStartView(
        order: _order,
        api: widget.api,
        busy: _busy,
        assignedAt: assigned,
        message: _message,
        callMessage: _callMessage,
        onCall: _callCustomer,
        onSpecialist: _openProfile() ?? (phone == null || phone.isEmpty ? null : () => dialSpecialist(phone)),
        onAssign: _pick,
        onReschedule: _reschedule,
        onCancel: _cancel,
        extras: [
          OrderWorkBlock.stages(_work, false),
          if (_order.specialistId != null) ...[
            const SizedBox(height: ZSpace.md),
            Builder(builder: _photos),
            OrderWorkBlock.comment(_work, false),
            const SizedBox(height: ZSpace.md),
            EstimatesSection(
              key: ValueKey('estimates-${_order.id}-${_order.status.name}'),
              orderId: _order.id,
              api: widget.api,
              order: _order,
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_order.status == OrderStatus.confirmed || _order.status == OrderStatus.assigned) return _beforeStart();
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final writable = _executing && PartnerAccessScope.of(context).canWriteJob;
    return Scaffold(
      body: Column(
        children: [
          OrderHeader(order: _order, busy: _busy, onReschedule: _reschedule),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(ZSpace.md),
              children: [
                if (isClosedWithoutWork(_order))
                  ClosedOrderBody(
                    key: ValueKey('closed-${_order.id}-${_order.status.name}'),
                    order: _order,
                    api: widget.api,
                    details: [
                      _summary(heading: false),
                      const SizedBox(height: ZSpace.md),
                      _specialist(),
                      OrderWorkBlock.stages(_work, false),
                      if (_order.specialistId != null) ...[
                        const SizedBox(height: ZSpace.md),
                        _photos(context),
                        OrderWorkBlock.comment(_work, false),
                      ],
                    ],
                  )
                else ...[
                  _summary(),
                  // Direct payment: a finished order's payment comes right after the order card.
                  if (_order.status == OrderStatus.completed && paymentsOf(widget.api) != null && PartnerAccessScope.of(context).canHandlePayments) ...[
                    const SizedBox(height: ZSpace.md),
                    OrderPaymentSection(
                      key: ValueKey('payment-${_order.id}'),
                      api: paymentsOf(widget.api)!,
                      orderId: _order.id,
                      orderNumber: _order.orderNumber,
                    ),
                  ],
                  OrderTimeline(order: _order, events: _events),
                  if (!_executing) ..._comment(),
                  const SizedBox(height: ZSpace.md),
                  _specialist(),
                  // Ref 18: before the work starts the customer's photos follow the executor.
                  if (!_executing) _problemPhotos(),
                  OrderWorkBlock.stages(_work, writable),
                  // Ref 24 order: executor, work stages, photos, master comment; the chronology and the estimate follow.
                  if (_order.specialistId != null) ...[
                    const SizedBox(height: ZSpace.md),
                    _photos(context),
                    OrderWorkBlock.comment(_work, writable),
                  ],
                  if (_executing) ..._comment(),
                  if (_executing) _problemPhotos(),
                  const SizedBox(height: ZSpace.lg),
                  HistorySection(orderId: _order.id, api: widget.api, order: _order),
                  if (_order.specialistId != null) ...[
                    const SizedBox(height: ZSpace.lg),
                    EstimatesSection(
                      key: ValueKey('estimates-${_order.id}-${_order.status.name}'),
                      orderId: _order.id,
                      api: widget.api,
                      order: _order,
                    ),
                  ],
                  if (_order.status == OrderStatus.completed) ...[
                    const SizedBox(height: ZSpace.lg),
                    FeedbackSection(
                      orderId: _order.id,
                      api: widget.api,
                      orderNumber: _order.orderNumber,
                      serviceTitle: _order.serviceTitle,
                      priceLabel: priceText(s, _order),
                    ),
                  ],
                ],
                if (_order.status == OrderStatus.enRoute) MasterLocationCard(key: ValueKey('location-${_order.id}'), api: widget.api, orderId: _order.id),
                if (_message != null) ...[
                  const SizedBox(height: ZSpace.md),
                  Text(
                    _message!,
                    key: const Key('order-message'),
                    style: t.bodyMedium?.copyWith(color: z.danger, fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: OrderBottomBar(
        order: _order,
        api: widget.api,
        busy: _busy,
        guard: _guard,
        onConfirm: _confirm,
        onDecline: _decline,
        onCancel: _cancel,
        onReschedule: _reschedule,
        onAssign: _pick,
      ),
    );
  }
}
