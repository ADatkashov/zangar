import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../auth/auth_guard.dart';
import '../orders/order_history_screen.dart';
import '../orders/orders_models.dart';
import '../orders/orders_widgets.dart' show statusText;
import '../orders/scope.dart';
import '../ui/strings.dart';

/// The newest active order, on top of Home. Draws nothing for a guest, without an active order or when it cannot be read.
class ActiveOrderCard extends StatefulWidget {
  const ActiveOrderCard({super.key, required this.refresh});

  /// Changes whenever Home was reloaded, so the order is read again with it.
  final Object? refresh;

  @override
  State<ActiveOrderCard> createState() => _ActiveOrderCardState();
}

class _ActiveOrderCardState extends State<ActiveOrderCard> {
  OrderCardData? _order;
  String? _lang;
  int _seq = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final lang = Strings.of(context).lang;
    if (lang != _lang) {
      _lang = lang;
      unawaited(_load());
    }
  }

  @override
  void didUpdateWidget(ActiveOrderCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refresh != widget.refresh) unawaited(_load());
  }

  Future<void> _load() async {
    final seq = ++_seq;
    if (!AuthGuard.isSignedIn(context)) {
      if (_order != null) setState(() => _order = null);
      return;
    }
    try {
      final page = await OrdersScope.of(context).api.orders(tab: OrdersTab.active, limit: 1, lang: _lang!);
      if (!mounted || seq != _seq) return;
      setState(() => _order = page.items.isEmpty ? null : page.items.first);
    } on Object {
      // Keep the last known order; the Orders tab is where a failure is reported.
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    return RealtimeRefresh(
      topics: const {RealtimeTopics.order},
      onRefresh: _load,
      child: order == null || !AuthGuard.isSignedIn(context) ? const SizedBox.shrink() : _card(context, order),
    );
  }

  Widget _card(BuildContext context, OrderCardData o) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Padding(
      padding: EdgeInsets.only(bottom: u(28)),
      child: Semantics(
        button: true,
        child: Material(
          color: c.card,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(u(34)), side: BorderSide(color: c.cardBorder)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: const Key('home-active-order'),
            onTap: () async {
              await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderHistoryScreen(orderId: o.id)));
              if (mounted) await _load();
            },
            child: Padding(
              padding: EdgeInsets.all(u(28)),
              child: Row(children: [
                Icon(Icons.handyman_outlined, size: u(58), color: c.accent),
                SizedBox(width: u(24)),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(o.serviceTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(30), weight: FontWeight.w800, color: c.ink)),
                    SizedBox(height: u(4)),
                    Text(
                      s['homeActiveOrder'].replaceFirst('{status}', statusText(s, o.status)).replaceFirst('{number}', o.orderNumber),
                      style: zHomeText(size: u(25), color: c.hint, height: 1.3),
                    ),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, size: u(48), color: c.hint),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
