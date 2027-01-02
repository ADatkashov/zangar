import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../realtime/live_reload.dart';
import 'employee_order_card.dart';
import 'employee_orders_screen.dart';
import 'order_screen.dart';
import 'strings.dart';
import 'team_v31.dart';

/// BZ-V3-075: the server refused to deactivate a specialist with live orders. Lists them, so they can be given
/// to someone else.
class DeactivationBlockedScreen extends StatefulWidget {
  const DeactivationBlockedScreen({super.key, required this.api, required this.specialist});
  final OrdersApi api;
  final Specialist specialist;

  @override
  State<DeactivationBlockedScreen> createState() => _DeactivationBlockedScreenState();
}

class _DeactivationBlockedScreenState extends State<DeactivationBlockedScreen> with LiveReload<DeactivationBlockedScreen> {
  List<Order> _open = const [];

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order};

  @override
  Future<void> liveReload() async {
    final all = await widget.api.list();
    if (!mounted) return;
    setState(() {
      _open = [
        for (final order in all)
          if (order.specialistId == widget.specialist.id && order.isOpen) order,
      ]..sort((a, b) => a.slot.compareTo(b.slot));
    });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await liveReload();
    } catch (_) {
      // The explanation stays; the button still leads to the specialist's orders.
    }
  }

  Future<void> _openOrder(Order order) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderScreen(order: order, api: widget.api)));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return TeamPage(
      title: s['employeeProfile'],
      bottom: (context) => FilledButton(
        key: const Key('blocked-to-orders'),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => EmployeeOrdersScreen(api: widget.api, specialist: widget.specialist)),
        ),
        child: Text(s['deactBlockedAction'], textAlign: TextAlign.center),
      ),
      builder: (context) {
        final z = ZV31.of(context);
        final specialty = widget.specialist.specialtyFor(s.lang);
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          children: [
            TeamPersonHeader(name: widget.specialist.name, lines: [if (specialty != null) Text(specialty)]),
            const SizedBox(height: 16),
            Container(
              key: const Key('deactivation-blocked'),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: z.warningBg, borderRadius: BorderRadius.circular(z.radiusCard)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.warning_amber_outlined, size: 20, color: z.warningFg),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s['deactBlockedTitle'], style: ZV31Text.captionStrong.copyWith(color: z.warningFg)),
                        Text(s['deactBlockedBody'], style: ZV31Text.caption.copyWith(color: z.warningFg)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            for (final order in _open)
              EmployeeOrderCard(key: Key('blocked-order-${order.id}'), order: order, onTap: () => _openOrder(order)),
          ],
        );
      },
    );
  }
}
