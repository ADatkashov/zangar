import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'feedback_section.dart';
import 'queue_screen.dart' show kindOf, statusLabel;
import 'strings.dart';

/// One order. Every press goes to the server and the screen shows the server's answer; the business never edits a status locally.
class OrderScreen extends StatefulWidget {
  const OrderScreen({super.key, required this.order, required this.api});
  final Order order;
  final OrdersApi api;

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  late Order _order = widget.order;
  bool _busy = false;
  String? _message;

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

  Future<bool> _ask(String title, String body, String confirm, Key confirmKey) async {
    final s = Strings.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s['back'])),
          TextButton(key: confirmKey, onPressed: () => Navigator.pop(ctx, true), child: Text(confirm)),
        ],
      ),
    );
    return yes == true;
  }

  Future<void> _pick() async {
    final s = Strings.of(context);
    List<Specialist> list;
    try {
      list = (await widget.api.specialists()).where((x) => x.active).toList();
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = s['actionFailed']);
      return;
    }
    if (!mounted) return;
    final picked = await showModalBottomSheet<Specialist>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(ZSpace.md), children: [
          Text(s['pickSpecialist'], style: Theme.of(ctx).textTheme.titleMedium),
          const SizedBox(height: ZSpace.sm),
          if (list.isEmpty) Padding(padding: const EdgeInsets.all(ZSpace.md), child: Text(s['noSpecialists'], key: const Key('no-specialists'))),
          for (final sp in list)
            ListTile(
              key: Key('pick-${sp.id}'),
              minVerticalPadding: ZSpace.sm,
              title: Text(sp.name),
              subtitle: Text(sp.linked ? s['linked'] : s['notLinked']),
              selected: sp.id == _order.specialistId,
              onTap: () => Navigator.pop(ctx, sp),
            ),
        ]),
      ),
    );
    if (picked != null) await _guard(() => widget.api.assign(_order.id, picked.id));
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final hasSpecialist = _order.specialistId != null;
    return Scaffold(
      appBar: AppBar(title: Text(_order.serviceTitle)),
      body: ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
        Align(alignment: Alignment.centerLeft, child: ZStatusBadge(key: const Key('order-status'), kind: kindOf(_order.status), label: statusLabel(s, _order.status))),
        const SizedBox(height: ZSpace.md),
        ZCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _Row(label: s['when'], value: formatWhen(s.lang, _order.slot)),
            const Divider(height: ZSpace.lg),
            _Row(label: s['address'], value: _order.address),
            const Divider(height: ZSpace.lg),
            _Row(label: s['note'], value: (_order.note == null || _order.note!.isEmpty) ? s['noNote'] : _order.note!),
            const Divider(height: ZSpace.lg),
            _Row(label: s['specialist'], value: _order.specialistName ?? s['noSpecialist'], valueKey: const Key('order-specialist')),
          ]),
        ),
        if (_order.status == OrderStatus.completed) ...[
          const SizedBox(height: ZSpace.lg),
          FeedbackSection(orderId: _order.id, api: widget.api),
        ],
        if (_message != null) ...[
          const SizedBox(height: ZSpace.md),
          Text(_message!, key: const Key('order-message'), style: t.bodyMedium?.copyWith(color: z.danger, fontWeight: FontWeight.w600)),
        ],
      ]),
      bottomNavigationBar: !(_order.canDecide || _order.canAssign || _order.canCancel)
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(ZSpace.md),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (_order.canDecide)
                    FilledButton(key: const Key('action-confirm'), onPressed: _busy ? null : () => _guard(() => widget.api.act(_order.id, OrderAction.confirm)), child: Text(_busy ? '…' : s['confirm'])),
                  if (_order.canAssign)
                    FilledButton(key: const Key('action-assign'), onPressed: _busy ? null : _pick, child: Text(hasSpecialist ? s['replace'] : s['assign'])),
                  if (_order.canDecide) ...[
                    const SizedBox(height: ZSpace.sm),
                    OutlinedButton(
                      key: const Key('action-decline'),
                      onPressed: _busy
                          ? null
                          : () async {
                              if (await _ask(s['declineTitle'], s['declineBody'], s['declineConfirm'], const Key('decline-confirm'))) {
                                await _guard(() => widget.api.act(_order.id, OrderAction.decline));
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
                              if (await _ask(s['cancelTitle'], s['cancelBody'], s['cancelConfirm'], const Key('cancel-confirm'))) {
                                await _guard(() => widget.api.act(_order.id, OrderAction.cancel));
                              }
                            },
                      child: Text(s['cancelOrder']),
                    ),
                  ],
                ]),
              ),
            ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, this.valueKey});
  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: t.bodyMedium?.copyWith(color: ZangarColors.of(context).muted)),
      Text(value, key: valueKey, style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
    ]);
  }
}
