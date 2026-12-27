import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import '../booking/scope.dart' show BookingScope;
import '../ui/strings.dart';
import 'orders_widgets.dart';

/// Where the order takes place, with the external navigator actions.
class OrderDestination extends StatefulWidget {
  const OrderDestination({super.key, required this.orderId, required this.address});

  final String orderId;
  final String address;

  @override
  State<OrderDestination> createState() => _OrderDestinationState();
}

class _OrderDestinationState extends State<OrderDestination> with AutomaticKeepAliveClientMixin {
  /// The order's point. The orders contract has none, so it is read from the booking request; null until that answered.
  ({double? latitude, double? longitude})? _point;
  bool _settled = false;
  bool _loading = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_settled) unawaited(_load());
  }

  @override
  void didUpdateWidget(OrderDestination old) {
    super.didUpdateWidget(old);
    // The screen rebuilds after a refresh: ask again if the point is still unknown.
    if (_point == null) unawaited(_load());
  }

  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    try {
      final draft = (await BookingScope.of(context).api.refresh(widget.orderId)).draft;
      _point = (latitude: draft.latitude, longitude: draft.longitude);
    } on Object {
      // No point: the address can still be copied.
    }
    _loading = false;
    if (mounted) setState(() => _settled = true);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (!_settled) return const SizedBox.shrink();
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      OrderSectionTitle(Strings.of(context)['orHAddress']),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: u(40)),
        child: Container(
          key: const Key('history-destination'),
          padding: EdgeInsets.all(u(28)),
          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(36)), border: Border.all(color: c.cardBorder)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.address, style: zHomeText(size: u(30), color: c.ink, height: 1.3)),
            SizedBox(height: u(20)),
            MapActionButtons(latitude: _point?.latitude, longitude: _point?.longitude, address: widget.address),
          ]),
        ),
      ),
    ]);
  }
}
