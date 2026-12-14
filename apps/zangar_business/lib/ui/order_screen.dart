import 'package:kunde_maps_sdk/kunde_maps_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'decline_sheet.dart';
import 'estimates_section.dart';
import 'feedback_section.dart';
import 'history_section.dart';
import 'reschedule_sheet.dart';
import 'queue_screen.dart' show DecisionDeadlineLabel, cancelCategoryLabel, cancelledByLabel, kindOf, statusLabel;
import 'services_screen.dart' show formatPrice;
import 'specialist_picker.dart';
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

  String _dateTimeLabel(Strings s) => formatWhen(s.lang, _order.slot);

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
    final title = _order.orderNumber.isNotEmpty ? '${s['orderDetails']} №${_order.orderNumber}' : s['orderDetails'];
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
                  const ZangarSparkleMark(size: 26, colors: [Colors.white, Color(0xFFE9E4FF), Color(0xFFCDBFFF)]),
                  const SizedBox(width: ZSpace.sm),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'ZANGAR',
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: t.titleSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.28), borderRadius: BorderRadius.circular(6)),
                          child: const Text(
                            'BUSINESS',
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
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
    return Row(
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
                    color: (done || i < current) ? Colors.white : Colors.transparent,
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
          if (i < labels.length - 1)
            SizedBox(
              width: 16,
              child: Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Container(
                  height: 2,
                  color: Colors.white.withValues(alpha: done || i < current ? 0.95 : 0.4),
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _photos(BuildContext context) {
    final s = Strings.of(context);
    String kind(String k) => s[switch (k) { 'before' => 'photoBefore', 'after' => 'photoAfter', _ => 'photoEvidence' }];
    return EvidencePhotos(
      key: ValueKey('photos-${_order.id}'),
      load: () async => [for (final p in await widget.api.photos(_order.id)) EvidencePhoto(id: p.id, kindLabel: kind(p.kind), sizeBytes: p.sizeBytes)],
      viewUrl: (photoId) => widget.api.photoViewUrl(_order.id, photoId),
      title: s['photosTitle'],
      emptyText: s['photosEmpty'],
      errorText: s['photosError'],
      retryLabel: s['retry'],
      viewFailedText: s['photoViewFailed'],
      closeLabel: s['close'],
    );
  }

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
                if (_order.cancelledBy != null) ...[
                  const SizedBox(height: ZSpace.sm),
                  _OrderFact(key: const Key('order-cancelled-by'), icon: Icons.cancel_outlined, value: cancelledByLabel(s, _order)),
                ],
                if (cancelCategoryLabel(s, _order) != null) ...[
                  const SizedBox(height: ZSpace.sm),
                  _OrderFact(key: const Key('order-cancel-category'), icon: Icons.label_outline, value: cancelCategoryLabel(s, _order)!),
                ],
              ],
            ),
          ),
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
                        s['specialist'],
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
                                '★ ${_executorStats!.ratingAvg == null ? '—' : _executorStats!.ratingAvg!.toStringAsFixed(1).replaceAll('.', s.lang == 'en' ? '.' : ',')} (${_executorStats!.completedOrders})',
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
                if (_order.canAssign) ...[
                  const SizedBox(height: ZSpace.sm),
                  FilledButton(
                    key: const Key('action-assign'),
                    onPressed: _busy ? null : _pick,
                    child: Text(hasSpecialist ? s['replace'] : s['assign']),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: ZSpace.lg),
          HistorySection(orderId: _order.id, api: widget.api),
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
            EstimatesSection(key: ValueKey('estimates-${_order.id}-${_order.status.name}'), orderId: _order.id, api: widget.api),
            const SizedBox(height: ZSpace.lg),
            _photos(context),
          ],
          if (_order.status == OrderStatus.completed) ...[
            const SizedBox(height: ZSpace.lg),
            FeedbackSection(orderId: _order.id, api: widget.api),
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
                            : () => _guard(
                                () => widget.api.act(
                                  _order.id,
                                  OrderAction.confirm,
                                ),
                              ),
                        child: Text(_busy ? '…' : s['confirm']),
                      ),
                    if (_order.canDecide) ...[
                      const SizedBox(height: ZSpace.sm),
                      OutlinedButton(
                        key: const Key('action-decline'),
                        onPressed: _busy
                            ? null
                            : () async {
                                final choice = await showDeclineSheet(context);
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
Future<bool> confirmOrderAction(
  BuildContext context,
  OrderAction action,
) async {
  final s = Strings.of(context);
  final key = action.name;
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

/// White reference card (20dp radius) over the page background; theme-aware surface.
class _RefCard extends StatelessWidget {
  const _RefCard({required this.child});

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

class _OrderFact extends StatelessWidget {
  const _OrderFact({super.key, required this.icon, required this.value});
  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = ZangarColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: colors.primary),
        const SizedBox(width: ZSpace.sm),
        Expanded(child: Text(value)),
      ],
    );
  }
}
