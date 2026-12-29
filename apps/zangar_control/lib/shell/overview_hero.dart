import 'package:material_ui/material_ui.dart';

import '../net/server_caps.dart';
import '../orders/orders_api.dart';
import '../ui/control_palette.dart';
import '../ui/strings.dart';
import '../ui/v2_blocks.dart';

/// The "home and repair" direction card: open orders from the list the dashboard already reads. A full list is only a
/// lower bound ("200+"); without a list no number is shown.
class HomeHero extends StatelessWidget {
  const HomeHero({super.key, required this.orders, this.onOrders});
  final List<ControlOrder>? orders;
  final VoidCallback? onOrders;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final list = orders;
    final open = list?.where((o) => o.isOpen).length;
    final more = list != null && list.length >= ServerCaps.orders ? '+' : '';
    return DirectionHero(
      key: const Key('overview-hero'),
      note: s['dashHeroNote'],
      title: s['domainHomeServices'],
      subtitle: s['dashHeroSubtitle'],
      icon: Icons.handyman_outlined,
      colors: controlHomeHero,
      count: open == null ? null : '${s['dashHeroActive']}: $open$more',
      actionKey: const Key('overview-hero-orders'),
      actionLabel: s['tabOrders'],
      onAction: onOrders,
    );
  }
}
