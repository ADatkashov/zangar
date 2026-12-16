import 'package:kunde_maps_sdk/kunde_maps_sdk.dart';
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
import 'order_history_screen.dart';
import 'reschedule_screen.dart';
import 'queue_screen.dart' show DecisionDeadlineLabel, actorLabel, cancelledByLabel, kindOf, priceText, statusLabel;
import 'services_screen.dart' show formatPrice;
import 'specialist_picker.dart';
import 'biz_chrome.dart';
import 'strings.dart';

/// Builds the order-location map. Injectable so widget tests substitute a harmless
/// container for the platform map view (the Client `AddressMapBuilder` pattern, ADR-010).
typedef OrderMapBuilder = Widget Function(BuildContext context, double latitude, double longitude);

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
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(s['close'])),
          ],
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
          final fresh = (await widget.api.list()).where(
            (o) => o.id == _order.id,
          );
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

  String? _priceLabel(Strings s) {
    final amount = _order.priceFrom;
    if (amount == null) return null;
    return switch (_order.priceType) {
      'fixed' => formatPrice(amount),
      'from' => '${s['priceFromPrefix']} ${formatPrice(amount)}',
      _ => null,
    };
  }

  String _dateTimeLabel(Strings s) => formatSlotRange(s, _order.slot, _order.slotMinutes);

  String _executorInitials() {
    final name = (_order.specialistName ?? '').trim();
    if (name.isEmpty) return '?';
    return name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).map((p) => String.fromCharCode(p.runes.first).toUpperCase()).join();
  }

  Widget _factRow(Strings s, IconData icon, String label, String value, {Key? valueKey, Widget? trailing}) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: const Color(0xFF7025EF), size: 22),
        const SizedBox(width: ZSpace.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: t.bodySmall?.copyWith(color: z.muted)),
              Text(value, key: valueKey, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: ZSpace.sm),
          trailing,
        ],
      ],
    );
  }

  Widget? _mapButton(Strings s) {
    if (_order.latitude == null || _order.longitude == null) return null;
    return IconButton(
      key: const Key('order-map-open'),
      tooltip: s['mapTitle'],
      onPressed: () {
        final ctx = _mapKey.currentContext;
        if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0.2);
      },
      icon: const Icon(Icons.map_outlined, color: Color(0xFF7025EF)),
      style: IconButton.styleFrom(
        backgroundColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  /// Violet reference header (ref 18): wordmark row, order title, lifecycle stepper.
  Widget _header(Strings s) {
    final t = Theme.of(context).textTheme;
    // Refs 24/30: in-execution and cancelled orders carry their own header
    // title with the order number as a subtitle.
    final inExecution = switch (_order.status) {
      OrderStatus.accepted || OrderStatus.enRoute || OrderStatus.arrived || OrderStatus.inProgress => true,
      _ => false,
    };
    final specialTitle = _order.status == OrderStatus.cancelled
        ? s['cancelledOrderTitle']
        : inExecution
            ? s['executionTitle']
            : null;
    final title = specialTitle ?? (_order.orderNumber.isNotEmpty ? '${s['orderDetails']} №${_order.orderNumber}' : s['orderDetails']);
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF5B21B6), Color(0xFF7025EF), Color(0xFF8B5CF6)],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.sm, ZSpace.xs, ZSpace.sm, ZSpace.md),
          child: Column(
            children: [
              Row(
                children: [
                  BackButton(color: Colors.white, onPressed: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: ZSpace.xs),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: MediaQuery.withNoTextScaling(child: const BizBrand())),
                    ),
                  ),
                  if (_order.canReschedule)
                    PopupMenuButton<String>(
                      key: const Key('order-menu'),
                      tooltip: s['reschedule'],
                      icon: const Icon(Icons.more_horiz, color: Colors.white),
                      enabled: !_busy,
                      onSelected: (_) => _reschedule(),
                      itemBuilder: (context) => [
                        PopupMenuItem(value: 'reschedule', child: Text(s['reschedule'])),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: ZSpace.sm),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
              ),
              if (specialTitle != null && _order.orderNumber.isNotEmpty) ...[
                const SizedBox(height: ZSpace.xs),
                Text(
                  '${s['orderWord']} №${_order.orderNumber}',
                  textAlign: TextAlign.center,
                  style: t.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.85)),
                ),
              ],
              const SizedBox(height: ZSpace.md),
              _stepper(s),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stepper(Strings s) {
    final t = Theme.of(context).textTheme;
    final labels = [s['stepCreated'], s['stepInWork'], s['stepExecution'], s['stepDone']];
    final current = switch (_order.status) {
      OrderStatus.pending ||
      OrderStatus.confirmed ||
      OrderStatus.declined ||
      OrderStatus.cancelled =>
        0,
      OrderStatus.assigned || OrderStatus.accepted || OrderStatus.enRoute => 1,
      OrderStatus.arrived || OrderStatus.inProgress => 2,
      OrderStatus.completed => 3,
    };
    final muted = _order.status == OrderStatus.declined || _order.status == OrderStatus.cancelled;
    final done = _order.status == OrderStatus.completed;
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          Expanded(
            child: Column(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (done || i < current) ? Colors.white : const Color(0xFF6F2CEA),
                    border: Border.all(color: Colors.white.withValues(alpha: muted ? 0.35 : 0.9), width: 2),
                  ),
                  child: Icon(
                    done || i < current
                        ? Icons.check
                        : i == current
                            ? Icons.play_arrow
                            : null,
                    size: 16,
                    color: const Color(0xFF7025EF),
                  ),
                ),
                const SizedBox(height: ZSpace.xs),
                Text(
                  labels[i],
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: muted ? 0.5 : (i <= current || done ? 1 : 0.65)),
                    fontWeight: i == current || done ? FontWeight.w700 : null,
                  ),
                ),
                if (_stepTimes[i] != null)
                  Text(_stepTimes[i]!, style: t.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.75))),
              ],
            ),
          ),
        ],
      ],
    );
    return LayoutBuilder(
      builder: (context, c) => Stack(
        children: [
          Positioned(
            top: 14,
            left: c.maxWidth / 8,
            right: c.maxWidth / 8,
            child: Container(height: 2, color: Colors.white.withValues(alpha: muted ? 0.3 : 0.7)),
          ),
          row,
        ],
      ),
    );
  }

  Widget _cancelledCard(Strings s) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final category = _order.cancelReasonCategory;
    final reason = category != null ? s['cancelCategory_$category'] : cancelledByLabel(s, _order);
    Widget row(Key key, IconData icon, Color iconColor, String title, String value) => Padding(
          key: key,
          padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconColor == const Color(0xFFE5484D) ? const Color(0xFFFDECEC) : (dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF)),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: ZSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    Text(value, style: t.bodyMedium?.copyWith(color: z.muted)),
                  ],
                ),
              ),
            ],
          ),
        );
    return _RefCard(
      key: const Key('order-cancelled-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row(const Key('order-cancel-category'), Icons.event_busy_outlined, const Color(0xFFE5484D), s['cancelCategoryTitle'], reason),
          Divider(height: 1, color: z.outline.withValues(alpha: 0.6)),
          row(const Key('order-cancelled-by'), Icons.person_outline, const Color(0xFF7025EF), s['cancelInitiator'], actorLabel(s, _order.cancelledBy ?? '')),
          if (_cancelledAt != null) ...[
            Divider(height: 1, color: z.outline.withValues(alpha: 0.6)),
            row(const Key('order-cancelled-at'), Icons.schedule_outlined, const Color(0xFF7025EF), s['cancelAtLabel'], formatDayTime(s, _cancelledAt!)),
          ],
        ],
      ),
    );
  }

  Widget _photos(BuildContext context) => _OrderInlinePhotos(
    key: ValueKey('photos-${_order.id}'),
    api: widget.api,
    order: _order,
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final hasSpecialist = _order.specialistId != null;
    return Scaffold(
      body: Column(
        children: [
          _header(s),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(ZSpace.md),
              children: [
          _RefCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(Icons.plumbing_outlined, color: Color(0xFF7025EF), size: 26),
                    ),
                    const SizedBox(width: ZSpace.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_order.serviceTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                          if (_order.urgent || _order.materialsNeeded) ...[
                            const SizedBox(height: ZSpace.xs),
                            Wrap(
                              spacing: ZSpace.xs,
                              runSpacing: ZSpace.xs,
                              children: [
                                if (_order.urgent) ZStatusBadge(kind: ZStatusKind.danger, label: s['urgentOrder']),
                                if (_order.materialsNeeded) ZStatusBadge(kind: ZStatusKind.neutral, label: s['materialsNeeded']),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: ZSpace.sm),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (_priceLabel(s) != null)
                            Text(
                              _priceLabel(s)!,
                              key: const Key('order-price'),
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          const SizedBox(height: ZSpace.xs),
                          ZStatusBadge(
                            key: const Key('order-status'),
                            kind: kindOf(_order.status),
                            label: statusLabel(s, _order.status),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.md),
                Divider(height: 1, color: z.outline.withValues(alpha: 0.6)),
                const SizedBox(height: ZSpace.sm),
                _factRow(s, Icons.location_on_outlined, s['address'], _order.address, trailing: _mapButton(s)),
                if (_order.latitude != null && _order.longitude != null) ...[
                  const SizedBox(height: ZSpace.sm),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(ZSpace.radius),
                    child: KeyedSubtree(
                      key: _mapKey,
                      child: SizedBox(
                        key: const Key('order-map'),
                        height: 200,
                        child: (widget.orderMapBuilder ?? _kundeOrderMap)(context, _order.latitude!, _order.longitude!),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: ZSpace.sm),
                _factRow(s, Icons.calendar_month_outlined, s['dateTimeLabel'], _dateTimeLabel(s)),
                if (_order.customerName != null) ...[
                  const SizedBox(height: ZSpace.sm),
                  _factRow(
                    s,
                    Icons.person_outline,
                    s['customer'],
                    _order.customerName!,
                    valueKey: const Key('order-customer'),
                    trailing: IconButton(
                      key: const Key('order-call-customer'),
                      tooltip: s['callCustomer'],
                      onPressed: _busy ? null : _callCustomer,
                      icon: const Icon(Icons.call_outlined, color: Color(0xFF7025EF)),
                      style: IconButton.styleFrom(
                        backgroundColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  if (_callMessage != null) ...[
                    const SizedBox(height: ZSpace.xs),
                    Text(_callMessage!, key: const Key('order-call-message'), style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  ],
                ],
                if (_order.canDecide && _order.decisionDeadline != null) ...[
                  const SizedBox(height: ZSpace.sm),
                  DecisionDeadlineLabel(key: const Key('order-decision-deadline'), deadline: _order.decisionDeadline!),
                ],
              ],
            ),
          ),
          // Ref 30: a cancelled order explains itself in its own card —
          // structured reason category, initiator role and, when the timeline
          // carries it, the cancellation time. Free-text reasons never show.
          if (_order.status == OrderStatus.cancelled) ...[
            const SizedBox(height: ZSpace.md),
            _cancelledCard(s),
          ],
          if (_order.note != null && _order.note!.trim().isNotEmpty) ...[
            const SizedBox(height: ZSpace.md),
            _RefCard(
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
                    decoration: BoxDecoration(color: z.skeleton.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(12)),
                    child: Text(_order.note!, style: t.bodyMedium),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: ZSpace.md),
          _RefCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.person_outline, color: Color(0xFF7025EF), size: 22),
                    const SizedBox(width: ZSpace.sm),
                    Flexible(
                      child: Text(
                        s['executorTitle'],
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.sm),
                if (!hasSpecialist)
                  Text(
                    s['noSpecialist'],
                    key: const Key('order-specialist'),
                    style: t.bodyMedium?.copyWith(color: z.muted),
                  )
                else
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
                        child: Text(
                          _executorInitials(),
                          style: t.titleMedium?.copyWith(color: const Color(0xFF7025EF), fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(width: ZSpace.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _order.specialistName ?? s['noSpecialist'],
                              key: const Key('order-specialist'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            if (_executor?.specialtyFor(s.lang) != null)
                              Text(_executor!.specialtyFor(s.lang)!, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall?.copyWith(color: z.muted)),
                            if (_executorStats != null)
                              Text(
                                '★ ${_executorStats!.ratingAvg == null ? '—' : _executorStats!.ratingAvg!.toStringAsFixed(1).replaceAll('.', s.lang == 'en' ? '.' : ',')} (${_executorStats!.completedOrders} ${s.lang == 'kk' ? s['activityOrder1'] : s.lang == 'en' ? (_executorStats!.completedOrders == 1 ? s['activityOrder1'] : s['activityOrder2']) : _executorStats!.completedOrders % 10 == 1 && _executorStats!.completedOrders % 100 != 11 ? s['activityOrder1'] : _executorStats!.completedOrders % 10 >= 2 && _executorStats!.completedOrders % 10 <= 4 && (_executorStats!.completedOrders % 100 < 10 || _executorStats!.completedOrders % 100 >= 20) ? s['activityOrder2'] : s['activityOrder5']})',
                                style: t.bodySmall?.copyWith(color: z.muted),
                              ),
                          ],
                        ),
                      ),
                      if (_executor?.phone != null && _executor!.phone!.isNotEmpty)
                        IconButton(
                          key: const Key('order-call-specialist'),
                          tooltip: s['callCustomer'],
                          onPressed: _busy ? null : _callSpecialist,
                          icon: const Icon(Icons.call_outlined, color: Color(0xFF7025EF)),
                          style: IconButton.styleFrom(
                            backgroundColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          // Ref 18: the executor card itself carries no action button; assign/replace
          // stays a separate full-width action below it.
          if (_order.canAssign) ...[
            const SizedBox(height: ZSpace.md),
            FilledButton(
              key: const Key('action-assign'),
              onPressed: _busy ? null : _pick,
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md)),
              child: Text(hasSpecialist ? s['replace'] : s['assign']),
            ),
          ],
          const SizedBox(height: ZSpace.lg),
          HistorySection(orderId: _order.id, api: widget.api, order: _order),
          if (_order.canReschedule) ...[
            const SizedBox(height: ZSpace.md),
            OutlinedButton.icon(
              key: const Key('action-reschedule'),
              onPressed: _busy ? null : _reschedule,
              icon: const Icon(Icons.event_repeat),
              label: Text(s['reschedule']),
            ),
          ],
          if (_order.specialistId != null) ...[
            const SizedBox(height: ZSpace.lg),
            EstimatesSection(key: ValueKey('estimates-${_order.id}-${_order.status.name}'), orderId: _order.id, api: widget.api, order: _order),
            const SizedBox(height: ZSpace.lg),
            _photos(context),
          ],
          if (_order.status == OrderStatus.completed) ...[
            const SizedBox(height: ZSpace.lg),
            FeedbackSection(orderId: _order.id, api: widget.api, orderNumber: _order.orderNumber, serviceTitle: _order.serviceTitle, priceLabel: _priceLabel(s)),
          ],
          if (_message != null) ...[
            const SizedBox(height: ZSpace.md),
            Text(
              _message!,
              key: const Key('order-message'),
              style: t.bodyMedium?.copyWith(
                color: z.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: !(_order.canDecide || _order.canCancel)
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
                                if (await confirmOrderAction(
                                      context,
                                      OrderAction.confirm,
                                      order: _order,
                                    ) &&
                                    mounted) {
                                  await _guard(
                                    () => widget.api.act(
                                      _order.id,
                                      OrderAction.confirm,
                                    ),
                                  );
                                  // Ref 20: a successful confirm lands on
                                  // the accepted screen (assign / to order).
                                  if (!mounted || !context.mounted) return;
                                  if (_message != null || _order.status != OrderStatus.confirmed) {
                                    return;
                                  }
                                  await Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => OrderAcceptedScreen(
                                        order: _order,
                                        onAssign: _pick,
                                        onCall: _callCustomer,
                                      ),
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
                    if (_order.canCancel && !_order.canDecide) ...[
                      const SizedBox(height: ZSpace.sm),
                      OutlinedButton(
                        key: const Key('action-cancel'),
                        onPressed: _busy
                            ? null
                            : () async {
                                if (await confirmOrderAction(
                                      context,
                                      OrderAction.cancel,
                                    ) &&
                                    mounted) {
                                  await _guard(
                                    () => widget.api.act(
                                      _order.id,
                                      OrderAction.cancel,
                                    ),
                                  );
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

/// The real map: the owner's KUNDE Maps SDK over the self-hosted PMTiles stack
/// (ADR-010). `fromEnvironment` supplies the DEV platform URLs by default; builds
/// for other environments pass the same dart-defines the KUNDE app uses. No API
/// key belongs in a mobile build.
Widget _kundeOrderMap(BuildContext context, double latitude, double longitude) {
  final point = GeoPoint(latitude, longitude);
  final dark = Theme.of(context).brightness == Brightness.dark;
  return KundeMapView(
    config: MapsConfig.fromEnvironment(language: Strings.of(context).lang),
    initialCenter: point,
    initialZoom: 15,
    dark: dark,
    onReady: (controller) => controller.markers.setAll([
      MapMarker(id: 'order', point: point, color: MapMarker.destination),
    ]),
  );
}

/// Shared confirmation for request decisions from the queue and detail.
/// Confirming acceptance uses the ref-19 bottom sheet (deadline + cost from
/// the order itself); other actions keep the plain dialog.
Future<bool> confirmOrderAction(
  BuildContext context,
  OrderAction action, {
  Order? order,
}) async {
  final s = Strings.of(context);
  final key = action.name;
  if (action == OrderAction.confirm && order != null) {
    final yes = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => _ConfirmAcceptSheet(order: order),
    );
    return yes == true;
  }
  final yes = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(s['${key}Title']),
      content: Text(s['${key}Body']),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(s['back']),
        ),
        TextButton(
          key: Key('$key-confirm'),
          onPressed: () => Navigator.pop(context, true),
          child: Text(s['${key}Confirm']),
        ),
      ],
    ),
  );
  return yes == true;
}

/// Ref-19 acceptance sheet: violet check emblem, the order number in the
/// body, and a lilac tile with the execution deadline (slot end) and cost.
class _ConfirmAcceptSheet extends StatelessWidget {
  const _ConfirmAcceptSheet({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = theme.brightness == Brightness.dark;
    final deadline = formatDayTime(s, order.slot.add(Duration(minutes: order.slotMinutes ?? 0)));
    final price = priceText(s, order);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: const BoxDecoration(
                      color: Color(0xFF7025EF),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.check, size: 40, color: Colors.white),
                  ),
                ),
              ),
            ),
            const SizedBox(height: ZSpace.md),
            Text(
              s['confirmTitle'],
              key: const Key('confirm-sheet-title'),
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: ZSpace.sm),
            Text(
              s['confirmBodyOrder'].replaceAll('{number}', order.orderNumber),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(color: colors.muted, fontSize: 17),
            ),
            const SizedBox(height: ZSpace.md),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.md),
              decoration: BoxDecoration(
                color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_month_outlined, color: Color(0xFF7025EF), size: 22),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s['confirmDeadline'], style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)),
                        Text(deadline, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                  if (price != null) ...[
                    Container(width: 1, height: 36, color: colors.outline.withValues(alpha: 0.7)),
                    const SizedBox(width: ZSpace.md),
                    const Icon(Icons.account_balance_wallet_outlined, color: Color(0xFF7025EF), size: 22),
                    const SizedBox(width: ZSpace.sm),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s['confirmCost'], style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)),
                        Text(price, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: ZSpace.lg),
            FilledButton(
              key: const Key('confirm-confirm'),
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md)),
              child: Text(s['confirmAccept']),
            ),
            const SizedBox(height: ZSpace.sm),
            OutlinedButton(
              key: const Key('confirm-cancel'),
              onPressed: () => Navigator.pop(context, false),
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md)),
              child: Text(s['cancel']),
            ),
          ],
        ),
      ),
    );
  }
}

/// White reference card (20dp radius) over the page background;theme-aware surface.
/// Ref-24 inline strip: «Фото с места работ» — first thumbnails plus an
/// «ещё» tile into the full photo report (ref 27). Loads when the section
/// first appears (specialist assigned), never before.
class _OrderInlinePhotos extends StatefulWidget {
  const _OrderInlinePhotos({super.key, required this.api, required this.order});
  final OrdersApi api;
  final Order order;

  @override
  State<_OrderInlinePhotos> createState() => _OrderInlinePhotosState();
}

class _OrderInlinePhotosState extends State<_OrderInlinePhotos> {
  List<OrderPhoto>? _photos;
  final Map<String, Future<String>> _thumbFutures = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final photos = await widget.api.photos(widget.order.id);
      if (mounted) setState(() => _photos = photos);
    } catch (_) {
      if (mounted) setState(() => _photos = const []);
    }
  }

  Future<String> _url(String photoId) => _thumbFutures.putIfAbsent(
    photoId,
    () => widget.api.photoViewUrl(widget.order.id, photoId),
  );

  void _openReport() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderPhotosScreen(api: widget.api, order: widget.order),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final photos = _photos;
    Widget thumb(OrderPhoto photo) => Material(
      color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: Key('inline-photo-${photo.id}'),
        borderRadius: BorderRadius.circular(14),
        onTap: _openReport,
        child: SizedBox(
          width: 84,
          height: 84,
          child: FutureBuilder<String>(
            future: _url(photo.id),
            builder: (context, snap) {
              final url = snap.data;
              if (snap.hasError) {
                return const Center(
                  child: Icon(
                    Icons.broken_image_outlined,
                    color: Color(0xFF7025EF),
                    size: 26,
                  ),
                );
              }
              if (url == null) {
                return const Center(
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                );
              }
              return ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) => const Center(
                    child: Icon(
                      Icons.broken_image_outlined,
                      color: Color(0xFF7025EF),
                      size: 26,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          s['photosOnSite'],
          style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: ZSpace.sm),
        _RefCard(
          child: photos == null
              ? const ZSkeleton(height: 84)
              : photos.isEmpty
              ? Text(
                  s['photosEmpty'],
                  style: t.bodyMedium?.copyWith(color: z.muted),
                )
              : Row(
                  children: [
                    for (final photo in photos.take(3)) ...[
                      thumb(photo),
                      const SizedBox(width: ZSpace.sm),
                    ],
                    if (photos.length > 3)
                      Material(
                        color: dark
                            ? const Color(0xFF2E2350)
                            : const Color(0xFFF1EBFF),
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          key: const Key('inline-photos-more'),
                          borderRadius: BorderRadius.circular(14),
                          onTap: _openReport,
                          child: SizedBox(
                            width: 84,
                            height: 84,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.photo_camera_outlined,
                                  color: Color(0xFF7025EF),
                                  size: 26,
                                ),
                                Text(
                                  s['photoMore'],
                                  style: t.bodySmall?.copyWith(
                                    color: const Color(0xFF7025EF),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _RefCard extends StatelessWidget {
  const _RefCard({super.key, required this.child});

  final Widget child;
  static const _padding = EdgeInsets.all(ZSpace.md);

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Material(
      color: z.card,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(20),
      child: Padding(padding: _padding, child: child),
    );
  }
}

