import 'package:kunde_maps_sdk/kunde_maps_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'decline_sheet.dart';
import 'estimates_section.dart';
import 'feedback_section.dart';
import 'history_section.dart';
import 'reschedule_sheet.dart';
import 'queue_screen.dart' show DecisionDeadlineLabel, cancelCategoryLabel, cancelledByLabel, kindOf, priceText, statusLabel;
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
      appBar: AppBar(title: Text(s['orderDetails'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          ZCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_order.orderNumber.isNotEmpty || _order.urgent || _order.materialsNeeded) ...[
                  Wrap(
                    spacing: ZSpace.sm,
                    runSpacing: ZSpace.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (_order.orderNumber.isNotEmpty)
                        Text('№ ${_order.orderNumber}', style: t.bodySmall?.copyWith(color: z.muted)),
                      if (_order.urgent) ZStatusBadge(kind: ZStatusKind.danger, label: s['urgentOrder']),
                      if (_order.materialsNeeded) ZStatusBadge(kind: ZStatusKind.neutral, label: s['materialsNeeded']),
                    ],
                  ),
                  const SizedBox(height: ZSpace.sm),
                ],
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: ZSpace.sm,
                  runSpacing: ZSpace.xs,
                  children: [
                    Text(_order.serviceTitle, style: t.titleMedium),
                    ZStatusBadge(
                      key: const Key('order-status'),
                      kind: kindOf(_order.status),
                      label: statusLabel(s, _order.status),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.md),
                _OrderFact(
                  icon: Icons.schedule,
                  value: formatWhen(s.lang, _order.slot),
                ),
                const SizedBox(height: ZSpace.sm),
                _OrderFact(
                  icon: Icons.location_on_outlined,
                  value: _order.address,
                ),
                if (_order.customerName != null) ...[
                  const SizedBox(height: ZSpace.sm),
                  _OrderFact(key: const Key('order-customer'), icon: Icons.person_outline, value: _order.customerName!),
                  const SizedBox(height: ZSpace.sm),
                  OutlinedButton.icon(
                    key: const Key('order-call-customer'),
                    onPressed: _busy ? null : _callCustomer,
                    icon: const Icon(Icons.call_outlined),
                    label: Text(s['callCustomer']),
                  ),
                  if (_callMessage != null) ...[
                    const SizedBox(height: ZSpace.sm),
                    Text(_callMessage!, key: const Key('order-call-message'), style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  ],
                ],
                if (_order.note != null && _order.note!.trim().isNotEmpty) ...[
                  const SizedBox(height: ZSpace.sm),
                  _OrderFact(icon: Icons.notes, value: _order.note!),
                ],
                if (priceText(s, _order) != null) ...[
                  const SizedBox(height: ZSpace.sm),
                  _OrderFact(key: const Key('order-price'), icon: Icons.payments_outlined, value: priceText(s, _order)!),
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
                if (_order.latitude != null && _order.longitude != null) ...[
                  const SizedBox(height: ZSpace.md),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(ZSpace.radius),
                    child: SizedBox(
                      key: const Key('order-map'),
                      height: 200,
                      child: (widget.orderMapBuilder ?? _kundeOrderMap)(context, _order.latitude!, _order.longitude!),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          ZCard(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: ZSpace.md,
              runSpacing: ZSpace.sm,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      s['specialist'],
                      style: t.bodySmall?.copyWith(color: z.muted),
                    ),
                    Text(
                      _order.specialistName ?? s['noSpecialist'],
                      key: const Key('order-specialist'),
                      style: t.titleMedium,
                    ),
                  ],
                ),
                if (_order.canAssign)
                  FilledButton(
                    key: const Key('action-assign'),
                    onPressed: _busy ? null : _pick,
                    child: Text(hasSpecialist ? s['replace'] : s['assign']),
                  ),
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
