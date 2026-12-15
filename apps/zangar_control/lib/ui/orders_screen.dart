import 'package:kunde_maps_sdk/kunde_maps_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import '../shell/overview_stats.dart';
import 'strings.dart';

String orderStatusLabel(Strings s, String status) => s['st_$status'];

ZStatusKind orderStatusKind(String status) => switch (status) {
  'pending' => ZStatusKind.pending,
  'completed' => ZStatusKind.success,
  'declined' || 'cancelled' => ZStatusKind.declined,
  'confirmed' => ZStatusKind.confirmed,
  _ => ZStatusKind.neutral,
};

String _when(Strings s, DateTime t) {
  String p(int n) => n.toString().padLeft(2, '0');
  return '${p(t.day)}.${p(t.month)}.${t.year}, ${p(t.hour)}:${p(t.minute)}';
}

/// Every order across partners, read from the server. A status filter narrows the list on the server; opening an order shows its history
/// and the photos the specialist uploaded.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, required this.api});
  final ControlOrdersApi api;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  static const _filters = [
    null,
    'pending',
    'confirmed',
    'assigned',
    'in_progress',
    'completed',
    'cancelled',
  ];
  List<ControlOrder>? _items;
  bool _failed = false;
  String? _filter;
  bool _problemsOnly = false;

  /// Active list token: a status, null (all), or the client-side 'problems' view.
  String? get _token => _problemsOnly ? 'problems' : _filter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final token = _token;
    setState(() {
      _failed = false;
      _items = null;
    });
    try {
      // The problems view (slot 038) has no server filter: fetch all, then keep
      // non-terminal orders whose slot already passed (same rule as the dashboard).
      final r = await widget.api.list(
        status: token == 'problems' ? null : token,
      );
      final visible = token == 'problems'
          ? problemOrders(r, DateTime.now())
          : r;
      if (mounted && token == _token) setState(() => _items = visible);
    } catch (_) {
      if (mounted && token == _token) setState(() => _failed = true);
    }
  }

  /// Monitoring summary (slot 036): per-status counts over the fetched list.
  Widget _summary(Strings s, List<ControlOrder> items) {
    final z = ZangarColors.of(context);
    final counts = statusCounts(items);
    Color colorFor(String status) => switch (orderStatusKind(status)) {
      ZStatusKind.pending => z.pending.fg,
      ZStatusKind.confirmed => const Color(0xFF7939E4),
      ZStatusKind.success => const Color(0xFF2FA46E),
      ZStatusKind.declined => const Color(0xFF9AA1AD),
      ZStatusKind.danger => z.danger,
      ZStatusKind.neutral => z.muted,
    };
    return Padding(
      key: const Key('orders-summary'),
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, 0),
      child: Wrap(
        spacing: ZSpace.xs,
        runSpacing: ZSpace.xs,
        children: [
          for (final entry in counts.entries)
            Chip(
              avatar: Icon(Icons.circle, size: 10, color: colorFor(entry.key)),
              label: Text('${orderStatusLabel(s, entry.key)} · ${entry.value}'),
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final items = _items;
    return Scaffold(
      appBar: AppBar(title: Text(s['ordersTitle'])),
      body: Column(
        children: [
          SizedBox(
            height: 54,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: ZSpace.md,
                vertical: ZSpace.xs,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final f in _filters) ...[
                    Padding(
                      padding: const EdgeInsets.only(right: ZSpace.xs),
                      child: ChoiceChip(
                        key: Key('filter-${f ?? 'all'}'),
                        label: Text(
                          f == null ? s['filterAll'] : orderStatusLabel(s, f),
                        ),
                        selected: !_problemsOnly && _filter == f,
                        onSelected: (_) {
                          _problemsOnly = false;
                          _filter = f;
                          _load();
                        },
                      ),
                    ),
                    if (f == null)
                      Padding(
                        padding: const EdgeInsets.only(right: ZSpace.xs),
                        child: ChoiceChip(
                          key: const Key('filter-problems'),
                          label: Text(s['dashNeedsAttention']),
                          selected: _problemsOnly,
                          onSelected: (_) {
                            _problemsOnly = true;
                            _load();
                          },
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
          if (items != null &&
              _filter == null &&
              !_problemsOnly &&
              items.isNotEmpty)
            _summary(s, items),
          Expanded(
            child: _failed
                ? ZStateView(
                    key: const Key('orders-failed'),
                    icon: Icons.cloud_off_outlined,
                    title: s['ordersFailed'],
                    actionLabel: s['retry'],
                    onAction: _load,
                  )
                : items == null
                ? ListView(
                    padding: const EdgeInsets.all(ZSpace.md),
                    children: [
                      for (var i = 0; i < 5; i++)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 10),
                          child: ZSkeleton(height: 84),
                        ),
                    ],
                  )
                : items.isEmpty
                ? ZStateView(
                    key: const Key('orders-empty'),
                    icon: Icons.inbox_outlined,
                    title: s['ordersEmptyTitle'],
                    message: s['ordersEmptyBody'],
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      key: const Key('orders-list'),
                      padding: const EdgeInsets.fromLTRB(
                        ZSpace.md,
                        ZSpace.xs,
                        ZSpace.md,
                        ZSpace.xl,
                      ),
                      children: [
                        for (final o in items)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: ZCard(
                              key: Key('order-${o.id}'),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => OrderDetailScreen(
                                    order: o,
                                    api: widget.api,
                                  ),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: ZSpace.sm,
                                    runSpacing: ZSpace.xs,
                                    children: [
                                      Text(
                                        o.serviceTitle,
                                        style: t.titleMedium,
                                      ),
                                      ZStatusBadge(
                                        kind: orderStatusKind(o.status),
                                        label: orderStatusLabel(s, o.status),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: ZSpace.xs),
                                  Text(
                                    '${o.partnerName} · ${_when(s, o.slot)}',
                                    style: t.bodyMedium?.copyWith(
                                      color: z.muted,
                                    ),
                                  ),
                                  Text(
                                    o.address,
                                    style: t.bodyMedium?.copyWith(
                                      color: z.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key, required this.order, required this.api});
  final ControlOrder order;
  final ControlOrdersApi api;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  List<AuditEvent>? _events;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final e = await widget.api.events(widget.order.id);
      if (mounted) setState(() => _events = e);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final o = widget.order;
    String kind(String k) =>
        s[switch (k) {
          'before' => 'photoBefore',
          'after' => 'photoAfter',
          _ => 'photoEvidence',
        }];
    final events = _events;
    return Scaffold(
      appBar: AppBar(title: Text(s['orderDetails'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          ZCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: ZSpace.sm,
                  runSpacing: ZSpace.xs,
                  children: [
                    Text(o.serviceTitle, style: t.titleMedium),
                    ZStatusBadge(
                      kind: orderStatusKind(o.status),
                      label: orderStatusLabel(s, o.status),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.sm),
                Text('${s['partner']}: ${o.partnerName}'),
                Text(
                  '${s['specialist']}: ${o.specialistName ?? s['noSpecialist']}',
                ),
                Text(_when(s, o.slot)),
                Text(o.address),
                if (o.hasMapPoint) ...[
                  const SizedBox(height: ZSpace.md),
                  _ControlOrderMap(order: o),
                ],
              ],
            ),
          ),
          const SizedBox(height: ZSpace.lg),
          Text(s['historyTitle'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          if (_failed) ...[
            Text(
              s['historyFailed'],
              key: const Key('history-failed'),
              style: t.bodyMedium?.copyWith(color: z.danger),
            ),
            TextButton(onPressed: _load, child: Text(s['retry'])),
          ] else if (events == null)
            const ZSkeleton(key: Key('history-loading'), height: 96)
          else
            for (var i = 0; i < events.length; i++)
              Padding(
                key: Key('event-$i'),
                padding: const EdgeInsets.only(bottom: ZSpace.sm),
                child: ZCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${s['act_${events[i].action}'] == 'act_${events[i].action}' ? events[i].action : s['act_${events[i].action}']} · ${orderStatusLabel(s, events[i].toStatus)}',
                        style: t.titleSmall,
                      ),
                      Text(
                        '${s['role_${events[i].actorRole}']} · ${_when(s, events[i].at)}',
                        style: t.bodySmall?.copyWith(color: z.muted),
                      ),
                      if ((events[i].detail ?? '').isNotEmpty)
                        Text(events[i].detail!),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: ZSpace.lg),
          EvidencePhotos(
            key: ValueKey('photos-${o.id}'),
            load: () async => [
              for (final p in await widget.api.photos(o.id))
                EvidencePhoto(
                  id: p.id,
                  kindLabel: kind(p.kind),
                  sizeBytes: p.sizeBytes,
                ),
            ],
            viewUrl: (photoId) => widget.api.photoViewUrl(o.id, photoId),
            title: s['photosTitle'],
            emptyText: s['photosEmpty'],
            errorText: s['photosError'],
            retryLabel: s['retry'],
            viewFailedText: s['photoViewFailed'],
            closeLabel: s['close'],
          ),
        ],
      ),
    );
  }
}

/// The order point on the owner's KUNDE Maps stack (kunde_maps_sdk over self-hosted PMTiles, ADR-010), the
/// same map Business and Pro show. Shown only when the order carries a customer point; the address text
/// above stays the fallback. No API key belongs in a mobile build (public quotas of the Maps platform).
class _ControlOrderMap extends StatelessWidget {
  const _ControlOrderMap({required this.order});

  final ControlOrder order;

  @override
  Widget build(BuildContext context) {
    final point = GeoPoint(order.latitude!, order.longitude!);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        key: const Key('order-map'),
        height: 220,
        child: KundeMapView(
          config: MapsConfig.fromEnvironment(
            language: Strings.of(context).lang,
          ),
          initialCenter: point,
          initialZoom: 15,
          dark: Theme.of(context).brightness == Brightness.dark,
          onReady: (controller) => controller.markers.setAll([
            MapMarker(id: 'order', point: point, color: MapMarker.destination),
          ]),
        ),
      ),
    );
  }
}
