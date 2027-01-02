import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../account/account_widgets.dart' show AccountTheme;
import '../auth/auth_guard.dart';
import '../orders/card_date.dart';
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

  /// V3.1: the dark "inverse" banner between the search field and the directions.
  Widget _card(BuildContext context, OrderCardData o) => AccountTheme(builder: (context) {
        final s = Strings.of(context);
        final z = ZV31.of(context);
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Semantics(
            button: true,
            child: Material(
              color: z.inverse,
              borderRadius: BorderRadius.circular(z.radiusCard),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const Key('home-active-order'),
                onTap: () async {
                  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderHistoryScreen(orderId: o.id)));
                  if (mounted) await _load();
                },
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: z.primary, borderRadius: BorderRadius.circular(z.radiusThumb)),
                      child: Icon(Icons.near_me_outlined, size: 20, color: z.onPrimary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                        Text(
                          statusText(s, o.status),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          // The frame shows no order number; a screen reader still gets it.
                          semanticsLabel: s['homeActiveOrder'].replaceFirst('{status}', statusText(s, o.status)).replaceFirst('{number}', o.orderNumber),
                          style: ZV31Text.subtitle.copyWith(color: z.onInverse),
                        ),
                        Text(
                          '${o.serviceTitle} · ${cardSlotText(s, o.slot, now: CityTime.now())}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: ZV31Text.caption.copyWith(color: z.onInverseMuted),
                        ),
                      ]),
                    ),
                    ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.onInverse),
                  ]),
                ),
              ),
            ),
          ),
        );
      });
}
