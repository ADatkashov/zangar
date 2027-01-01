import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatTime;
import 'master_location.dart';
import 'scope.dart';

/// Shown on an order that is on the way, and only while the specialist shares their position: when it was last
/// reported and a button to see it in an external map. No map is drawn here.
class MasterLocationCard extends StatefulWidget {
  const MasterLocationCard({super.key, required this.orderId, required this.revision});

  final String orderId;

  /// A new value (the order was re-read) re-reads the position too: switching sharing off sends no signal.
  final Object revision;

  @override
  State<MasterLocationCard> createState() => _MasterLocationCardState();
}

class _MasterLocationCardState extends State<MasterLocationCard> with AutomaticKeepAliveClientMixin {
  MasterLocation? _location;
  int _seq = 0;
  bool _started = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      unawaited(_load());
    }
  }

  @override
  void didUpdateWidget(MasterLocationCard old) {
    super.didUpdateWidget(old);
    if (old.revision != widget.revision || old.orderId != widget.orderId) unawaited(_load());
  }

  Future<void> _load() async {
    final api = masterLocationApiOf(OrdersScope.of(context).api);
    if (api == null) return;
    final seq = ++_seq;
    try {
      final location = await api.masterLocation(widget.orderId);
      if (mounted && seq == _seq) setState(() => _location = location);
    } on Object {
      // Kept as shown, with its own time; the next signal or re-read tries again.
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RealtimeRefresh(
      topics: const {RealtimeTopics.location},
      bookingId: widget.orderId,
      onRefresh: _load,
      child: _card(context),
    );
  }

  Widget _card(BuildContext context) {
    final l = _location;
    if (l == null || !l.sharing || MapDestination.tryParse(l.latitude, l.longitude) == null) return const SizedBox.shrink();
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final at = l.recordedAt == null ? null : CityTime.tryParse(l.recordedAt!);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Card(
        key: const Key('history-master-location'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
            Text(s['orLocationTitle'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
            if (at != null) Text(s['orLocationUpdated'].replaceAll('{time}', formatTime(at)), key: const Key('history-master-location-time'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            MapActionButtons(latitude: l.latitude, longitude: l.longitude, showRoute: false),
          ]),
        ),
      ),
    );
  }
}
