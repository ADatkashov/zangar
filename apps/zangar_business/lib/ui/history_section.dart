import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'order_history_screen.dart';
import 'order_presentation.dart' show actorLabel, eventActionLabel;
import 'strings.dart';
import '../realtime/live_reload.dart';

/// The partner-visible history of one order (`GET /partner/booking-requests/{id}/events`):
/// actions with actor roles and times. Subjects and event details never reach this screen.
class HistorySection extends StatefulWidget {
  const HistorySection({super.key, required this.orderId, required this.api, this.order});
  final String orderId;
  final OrdersApi api;

  /// When present, the section header opens the full chronology screen (ref 29).
  final Order? order;

  @override
  State<HistorySection> createState() => _HistorySectionState();
}

class _HistorySectionState extends State<HistorySection> with LiveReload<HistorySection> {
  List<OrderEvent>? _events;
  bool _failed = false;

  @override
  String get liveBookingId => widget.orderId;

  @override
  Future<void> liveReload() async {
    final events = await widget.api.events(widget.orderId);
    if (mounted) setState(() { _events = events; _failed = false; });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final events = await widget.api.events(widget.orderId);
      if (mounted) setState(() => _events = events);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    if (_failed) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s['historyFailed'], key: const Key('history-failed'), style: t.bodyMedium?.copyWith(color: z.danger)),
        TextButton(key: const Key('history-retry'), onPressed: _load, child: Text(s['retry'])),
      ]);
    }
    final events = _events;
    if (events == null) return const ZSkeleton(key: Key('history-loading'), height: 72);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      InkWell(
        key: const Key('history-open'),
        onTap: widget.order == null
            ? null
            : () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => OrderHistoryScreen(api: widget.api, order: widget.order!)),
                );
                if (mounted) await _load();
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
          child: Row(
            children: [
              Expanded(child: Text(s['historyTitle'], style: t.titleMedium)),
              if (widget.order != null) const Icon(Icons.chevron_right, size: 20),
            ],
          ),
        ),
      ),
      const SizedBox(height: ZSpace.sm),
      if (events.isEmpty)
        Text(s['historyEmpty'], key: const Key('history-empty'), style: t.bodyMedium?.copyWith(color: z.muted))
      else
        ZCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < events.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : ZSpace.sm, bottom: i == events.length - 1 ? 0 : ZSpace.sm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${eventActionLabel(s, events[i].action)} · ${actorLabel(s, events[i].actorRole)}',
                              key: Key('history-event-$i'),
                              style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              formatWhen(s.lang, events[i].at),
                              style: t.bodySmall?.copyWith(color: z.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
    ]);
  }
}
