import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'decline_screen.dart';
import 'estimates_section.dart';
import 'feedback_section.dart';
import 'history_section.dart';
import 'order_accepted_screen.dart';
import 'reschedule_screen.dart';
import 'order_presentation.dart';
import 'specialist_picker.dart';
import 'strings.dart';
import 'order_surface.dart';
import 'order_header.dart';
import 'order_specialist_card.dart';
import 'order_confirmation.dart';
import 'order_cancellation_card.dart';
import 'order_summary_card.dart';
import 'order_inline_photos.dart';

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

class _OrderScreenState extends State<OrderScreen> {
  late Order _order = widget.order;
  bool _busy = false;
  String? _message;
  String? _callMessage;
  Specialist? _executor;
  SpecialistStats? _executorStats;
  final Map<int, String> _stepTimes = {};
  DateTime? _cancelledAt;

  @override
  void initState() {
    super.initState();
    _loadExtras();
  }

  /// Best-effort enrichment for the reference-style header/executor card: the assigned
  /// specialist's own profile fields and stats, plus stepper times from the server timeline.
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
    try {
      final events = await widget.api.events(_order.id);
      if (!mounted || events.isEmpty) return;
      String hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
      final firstAt = events.first.at;
      DateTime? statusAt(String to) {
        for (final e in events) {
          if (e.toStatus == to) return e.at;
        }
        return null;
      }

      setState(() {
        for (final e in events) {
          if (e.toStatus == 'cancelled') _cancelledAt = e.at;
        }
        _stepTimes[0] = hhmm(firstAt);
        final started = statusAt('in_progress') ?? statusAt('accepted');
        if (started != null) _stepTimes[1] = hhmm(started);
        final arrived = statusAt('arrived');
        if (arrived != null) _stepTimes[2] = hhmm(arrived);
        final done = statusAt('completed');
        if (done != null) _stepTimes[3] = hhmm(done);
      });
    } catch (_) {
      // stepper labels render without times
    }
  }

  Future<void> _callSpecialist() async {
    final phone = _executor?.phone;
    if (phone == null || phone.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: phone.replaceAll(' ', ''));
    try {
      await launchUrl(uri);
    } catch (_) {
      // no dialer on this device: the number stays visible on the card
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
        _order = o;
        _busy = false;
      });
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
    final slot = await pickSlot(context, widget.api, _order);
    if (!mounted || slot == null) return;
    await _guard(() => widget.api.reschedule(_order.id, slot));
  }

  final _mapKey = GlobalKey();

  Widget _photos(BuildContext context) => OrderInlinePhotos(key: ValueKey('photos-${_order.id}'), api: widget.api, order: _order);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final hasSpecialist = _order.specialistId != null;
    return Scaffold(
      body: Column(
        children: [
          OrderHeader(order: _order, busy: _busy, stepTimes: _stepTimes, onReschedule: _reschedule),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(ZSpace.md),
              children: [
                OrderSummaryCard(
                  order: _order,
                  mapKey: _mapKey,
                  busy: _busy,
                  onCall: _callCustomer,
                  callMessage: _callMessage,
                  orderMapBuilder: widget.orderMapBuilder,
                ),
                // Ref 30: a cancelled order explains itself in its own card —
                // structured reason category, initiator role and, when the timeline
                // carries it, the cancellation time. Free-text reasons never show.
                if (_order.status == OrderStatus.cancelled) ...[
                  const SizedBox(height: ZSpace.md),
                  OrderCancellationCard(order: _order, cancelledAt: _cancelledAt),
                ],
                if (_order.note != null && _order.note!.trim().isNotEmpty) ...[
                  const SizedBox(height: ZSpace.md),
                  OrderSurface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.chat_bubble_outline, color: Color(0xFF7025EF), size: 20),
                            const SizedBox(width: ZSpace.sm),
                            Flexible(
                              child: Text(
                                s['customerComment'],
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: ZSpace.sm),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(ZSpace.sm),
                          decoration: BoxDecoration(
                            color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2E2350) : const Color(0xFFEAECFB),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(_order.note!, style: t.bodyMedium),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: ZSpace.md),
                OrderSpecialistCard(
                  order: _order,
                  specialist: _executor,
                  stats: _executorStats,
                  busy: _busy,
                  onCall: _callSpecialist,
                ),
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
                  const SizedBox(height: ZSpace.lg),
                  _photos(context),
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
      bottomNavigationBar: !(_order.canDecide || _order.canCancel || _order.canAssign || _order.canReschedule)
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(ZSpace.md),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_order.canDecide)
                      FilledButton(
                        key: const Key('action-confirm'),
                        onPressed: _busy
                            ? null
                            : () async {
                                if (await confirmOrderAction(context, OrderAction.confirm, order: _order) && mounted) {
                                  await _guard(() => widget.api.act(_order.id, OrderAction.confirm));
                                  // Ref 20: a successful confirm lands on
                                  // the accepted screen (assign / to order).
                                  if (!mounted || !context.mounted) return;
                                  if (_message != null || _order.status != OrderStatus.confirmed) {
                                    return;
                                  }
                                  await Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => OrderAcceptedScreen(order: _order, onAssign: _pick, onCall: _callCustomer),
                                    ),
                                  );
                                }
                              },
                        child: Text(_busy ? '…' : s['confirm']),
                      ),
                    if (_order.canDecide) ...[
                      const SizedBox(height: ZSpace.sm),
                      OutlinedButton(
                        key: const Key('action-decline'),
                        onPressed: _busy
                            ? null
                            : () async {
                                final choice = await showDeclineScreen(context, _order);
                                if (choice != null && mounted) {
                                  await _guard(
                                    () => widget.api.act(
                                      _order.id,
                                      OrderAction.decline,
                                      declineReason: choice.reason,
                                      declineComment: choice.comment,
                                    ),
                                  );
                                }
                              },
                        child: Text(s['decline']),
                      ),
                    ],
                    if (!_order.canDecide && (_order.canReschedule || _order.canAssign))
                      // Ref 18 bottom bar: outlined secondary + filled primary side by side.
                      Row(
                        children: [
                          if (_order.canReschedule)
                            Expanded(
                              child: OutlinedButton(
                                key: const Key('action-reschedule'),
                                onPressed: _busy ? null : _reschedule,
                                child: Text(s['reschedule'], maxLines: 1, overflow: TextOverflow.ellipsis),
                              ),
                            ),
                          if (_order.canReschedule && _order.canAssign) const SizedBox(width: ZSpace.sm),
                          if (_order.canAssign)
                            Expanded(
                              child: FilledButton(
                                key: const Key('action-assign'),
                                onPressed: _busy ? null : _pick,
                                child: Text(hasSpecialist ? s['replace'] : s['assign'], maxLines: 1, overflow: TextOverflow.ellipsis),
                              ),
                            ),
                        ],
                      ),
                    if (_order.canCancel && !_order.canDecide) ...[
                      const SizedBox(height: ZSpace.sm),
                      OutlinedButton(
                        key: const Key('action-cancel'),
                        onPressed: _busy
                            ? null
                            : () async {
                                if (await confirmOrderAction(context, OrderAction.cancel) && mounted) {
                                  await _guard(() => widget.api.act(_order.id, OrderAction.cancel));
                                }
                              },
                        child: Text(s['cancelOrder']),
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}
