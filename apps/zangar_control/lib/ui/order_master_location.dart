import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../orders/master_location_api.dart';
import '../realtime/live.dart';
import 'localization/loc.dart';
import 'order_presentation.dart';
import 'strings.dart';

/// The master's live position under the order address. Takes no space unless the server says it is shared.
class OrderMasterLocation extends StatefulWidget {
  const OrderMasterLocation({super.key, required this.orderId, required this.api});

  final String orderId;
  final MasterLocationApi api;

  @override
  State<OrderMasterLocation> createState() => _OrderMasterLocationState();
}

class _OrderMasterLocationState extends State<OrderMasterLocation> {
  MasterLocation? _location;
  bool _asked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked || !AccessScope.can(context, Perm.ordersRead)) return;
    _asked = true;
    _load();
  }

  Future<void> _load() async {
    if (!_asked) return;
    try {
      final location = await widget.api.read(widget.orderId);
      if (mounted) setState(() => _location = location);
    } on Object {
      // The last shown position keeps its own time; nothing is shown when there was none.
    }
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: LiveTopics.location,
    bookingId: widget.orderId,
    onRefresh: _load,
    child: _content(context),
  );

  Widget _content(BuildContext context) {
    final location = _location;
    if (location == null) return const SizedBox.shrink();
    final s = Strings.of(context);
    final l = Loc.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final accuracy = location.accuracyMeters;
    return Column(
      key: const Key('detail-master-location'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: ZSpace.md),
        Text(l['live.masterLocation'], style: t.titleSmall),
        Text(
          '${l['live.updated']}: ${orderTimestamp(s, location.recordedAt)}'
          '${accuracy == null ? '' : ' · ±$accuracy ${l['live.meters']}'}',
          style: t.bodySmall?.copyWith(color: z.muted),
        ),
        const SizedBox(height: ZSpace.xs),
        MapActionButtons(latitude: location.latitude, longitude: location.longitude, showRoute: false),
      ],
    );
  }
}
