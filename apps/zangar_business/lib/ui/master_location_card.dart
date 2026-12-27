import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import '../orders/master_location.dart';
import '../orders/orders_api.dart';
import '../realtime/live_reload.dart';
import 'strings.dart';

/// The shared position of the master on the way: last update time and a button to the external map.
/// Nothing is shown while the master does not share.
class MasterLocationCard extends StatefulWidget {
  const MasterLocationCard({super.key, required this.api, required this.orderId, this.recheck = const Duration(minutes: 1)});
  final OrdersApi api;
  final String orderId;

  /// Turning sharing off (or a position going stale) sends no signal, so a shown position is re-asked.
  final Duration recheck;

  @override
  State<MasterLocationCard> createState() => _MasterLocationCardState();
}

class _MasterLocationCardState extends State<MasterLocationCard> with LiveReload<MasterLocationCard> {
  late final MasterLocationApi? _api = MasterLocationApi.forOrders(widget.api);
  MasterLocation? _location;
  Timer? _timer;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.location, RealtimeTopics.order};

  @override
  String get liveBookingId => widget.orderId;

  @override
  void initState() {
    super.initState();
    unawaited(liveReload());
  }

  @override
  Future<void> liveReload() async {
    final api = _api;
    if (api == null) return;
    try {
      final location = await api.masterLocation(widget.orderId);
      if (!mounted) return;
      setState(() => _location = location);
    } catch (_) {
      // a network failure keeps the last answer; its time stays visible
    }
    if (!mounted) return;
    if (_location == null) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer.periodic(widget.recheck, (_) => unawaited(liveReload()));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final location = _location;
    if (location == null) return const SizedBox.shrink();
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final at = location.recordedAt;
    final accuracy = location.accuracyMeters;
    return Card(
      key: const Key('master-location'),
      margin: const EdgeInsets.only(top: ZSpace.md),
      child: Padding(
        padding: const EdgeInsets.all(ZSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s['masterLocationTitle'], style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            if (at != null) Text(s['masterLocationUpdated'].replaceAll('{time}', formatDayTime(s, at)), key: const Key('master-location-time')),
            if (accuracy != null) Text(s['masterLocationAccuracy'].replaceAll('{meters}', '${accuracy.round()}')),
            const SizedBox(height: ZSpace.sm),
            MapActionButtons(latitude: location.latitude, longitude: location.longitude, showRoute: false),
          ],
        ),
      ),
    );
  }
}
