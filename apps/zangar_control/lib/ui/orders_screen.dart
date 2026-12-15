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
  /// Monitoring segments (ref 164): (id, label key). Counts and filtering are computed
  /// client-side over the fetched list — the server list is capped, so every count is
  /// an honest lower bound at the cap, never a fabricated total.
  static const _segments = <(String, String)>[
    ('all', 'ordSegAll'),
    ('active', 'ordSegActive'),
    ('scheduled', 'ordSegScheduled'),
    ('completed', 'ordSegCompleted'),
    ('problems', 'ordSegProblems'),
  ];
  static const _inWork = {'accepted', 'en_route', 'arrived', 'in_progress'};
  static const _scheduled = {'pending', 'confirmed', 'assigned'};

  List<ControlOrder>? _items;
  bool _failed = false;
  String _segment = 'all';
  String _query = '';
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _failed = false;
      _items = null;
    });
    try {
      final r = await widget.api.list();
      if (mounted) setState(() => _items = r);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  bool _inSegment(ControlOrder o, Set<String> problemIds) => switch (_segment) {
    'active' => _inWork.contains(o.status),
    'scheduled' => _scheduled.contains(o.status),
    'completed' => o.status == 'completed',
    'problems' => problemIds.contains(o.id),
    _ => true,
  };

  bool _matches(ControlOrder o) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final hay =
        '${o.orderNumber} ${o.serviceTitle} ${o.partnerName} ${o.specialistName ?? ''} ${o.address}'
            .toLowerCase();
    return hay.contains(q);
  }

  String _priceText(Strings s, ControlOrder o) {
    final amount = o.priceFrom;
    if (amount == null) return '—';
    final digits = '$amount';
    final grouped = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) grouped.write(' ');
      grouped.write(digits[i]);
    }
    final symbol = (o.currency ?? 'KZT') == 'KZT' ? '₸' : o.currency!;
    return switch (o.priceType) {
      'fixed' => '$grouped $symbol',
      'from' => '${s['priceFromPrefix']} $grouped $symbol',
      _ => '—',
    };
  }

  String _timeRange(ControlOrder o) {
    String p(int n) => n.toString().padLeft(2, '0');
    final mins = o.slotMinutes;
    if (mins == null || mins <= 0) return _when(Strings.of(context), o.slot);
    final end = o.slot.add(Duration(minutes: mins));
    return '${p(o.slot.day)}.${p(o.slot.month)} ${p(o.slot.hour)}:${p(o.slot.minute)} – ${p(end.hour)}:${p(end.minute)}';
  }

  Widget _kpi(
    Strings s,
    String key,
    String label,
    int? value,
    IconData icon,
    Color tint, {
    String? delta,
  }) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: ZSpace.md),
      child: SizedBox(
        width: 214,
        child: ZCard(
          key: Key(key),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 21, color: tint),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: t.bodySmall?.copyWith(color: z.muted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Row(
                      children: [
                        Text(
                          value == null ? '—' : '$value',
                          style: t.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (delta != null) ...[
                          const SizedBox(width: 6),
                          Text(
                            delta,
                            style: t.bodySmall?.copyWith(
                              color: const Color(0xFF16A34A),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final all = _items;
    final now = DateTime.now();
    final problemIds = all == null
        ? <String>{}
        : problemOrders(all, now).map((o) => o.id).toSet();
    final visible = all == null
        ? const <ControlOrder>[]
        : [
            for (final o in all)
              if (_inSegment(o, problemIds) && _matches(o)) o,
          ];
    int segCount(String id) => all == null
        ? 0
        : switch (id) {
            'active' => all.where((o) => _inWork.contains(o.status)).length,
            'scheduled' =>
              all.where((o) => _scheduled.contains(o.status)).length,
            'completed' => all.where((o) => o.status == 'completed').length,
            'problems' => problemIds.length,
            _ => all.length,
          };
    final doneToday = all
        ?.where(
          (o) =>
              o.status == 'completed' &&
              o.createdAt.year == now.year &&
              o.createdAt.month == now.month &&
              o.createdAt.day == now.day,
        )
        .length;
    final doneYesterday = all?.where((o) {
      final y = now.subtract(const Duration(days: 1));
      return o.status == 'completed' &&
          o.createdAt.year == y.year &&
          o.createdAt.month == y.month &&
          o.createdAt.day == y.day;
    }).length;
    final doneDelta =
        (doneToday != null && doneYesterday != null && doneYesterday > 0)
        ? '${doneToday >= doneYesterday ? '+' : ''}${((doneToday - doneYesterday) / doneYesterday * 100).round()}%'
        : null;
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (all != null)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(
                ZSpace.md,
                ZSpace.md,
                ZSpace.md,
                0,
              ),
              child: Row(
                children: [
                  _kpi(
                    s,
                    'kpi-active',
                    s['ordKpiActive'],
                    all.where((o) => o.isOpen).length,
                    Icons.shopping_bag_outlined,
                    const Color(0xFF7939E4),
                  ),
                  _kpi(
                    s,
                    'kpi-work',
                    s['ordKpiWork'],
                    segCount('active'),
                    Icons.schedule_outlined,
                    const Color(0xFF7939E4),
                  ),
                  _kpi(
                    s,
                    'kpi-scheduled',
                    s['ordKpiScheduled'],
                    segCount('scheduled'),
                    Icons.calendar_month_outlined,
                    const Color(0xFF7939E4),
                  ),
                  _kpi(
                    s,
                    'kpi-done',
                    s['ordKpiDoneToday'],
                    doneToday,
                    Icons.check_circle_outline,
                    const Color(0xFF2FA46E),
                    delta: doneDelta,
                  ),
                  _kpi(
                    s,
                    'kpi-problems',
                    s['ordSegProblems'],
                    problemIds.length,
                    Icons.warning_amber_outlined,
                    z.danger,
                  ),
                ],
              ),
            ),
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
                  for (final (id, labelKey) in _segments)
                    Padding(
                      padding: const EdgeInsets.only(right: ZSpace.xs),
                      child: ChoiceChip(
                        key: Key('seg-$id'),
                        label: Text('${s[labelKey]} (${segCount(id)})'),
                        selected: _segment == id,
                        onSelected: (_) => setState(() => _segment = id),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ZSpace.md,
              0,
              ZSpace.md,
              ZSpace.sm,
            ),
            child: TextField(
              key: const Key('orders-search'),
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: s['ordersSearchHint'],
                prefixIcon: const Icon(Icons.search),
                isDense: true,
              ),
            ),
          ),
          Expanded(
            child: _failed
                ? ZStateView(
                    key: const Key('orders-failed'),
                    icon: Icons.cloud_off_outlined,
                    title: s['ordersFailed'],
                    actionLabel: s['retry'],
                    onAction: _load,
                  )
                : all == null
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
                : visible.isEmpty
                ? ZStateView(
                    key: const Key('orders-empty'),
                    icon: Icons.inbox_outlined,
                    title: s['ordersEmptyTitle'],
                    message: s['ordersEmptyBody'],
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: LayoutBuilder(
                      builder: (context, bounds) => bounds.maxWidth >= 960
                          ? _table(s, visible)
                          : _cards(s, visible),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _cards(Strings s, List<ControlOrder> items) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView(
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
              onTap: () => _open(o),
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
                  const SizedBox(height: ZSpace.xs),
                  Text(
                    '${o.orderNumber.isEmpty ? o.partnerName : '${o.orderNumber} · ${o.partnerName}'} · ${_when(s, o.slot)}',
                    style: t.bodyMedium?.copyWith(color: z.muted),
                  ),
                  Text(
                    o.address,
                    style: t.bodyMedium?.copyWith(color: z.muted),
                  ),
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: ZSpace.sm),
          child: Text(
            '${s['ordersShown']}: ${items.length}',
            key: const Key('orders-shown'),
            style: t.bodySmall,
          ),
        ),
      ],
    );
  }

  Widget _table(Strings s, List<ControlOrder> items) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    Widget cell(
      String text,
      int flex, {
      TextAlign align = TextAlign.start,
      FontWeight? weight,
    }) => Expanded(
      flex: flex,
      child: Text(
        text,
        textAlign: align,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: t.bodyMedium?.copyWith(fontWeight: weight),
      ),
    );
    Widget head(String text, int flex, {TextAlign align = TextAlign.start}) =>
        Expanded(
          flex: flex,
          child: Text(
            text,
            textAlign: align,
            style: t.bodySmall?.copyWith(
              color: z.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
    return ListView(
      key: const Key('orders-list'),
      padding: const EdgeInsets.fromLTRB(
        ZSpace.md,
        ZSpace.xs,
        ZSpace.md,
        ZSpace.xl,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: ZSpace.sm,
            vertical: ZSpace.sm,
          ),
          child: Row(
            children: [
              head(s['ordersThNumber'], 14),
              head(s['ordersThService'], 26),
              head(s['ordersThCompany'], 20),
              head(s['ordersThAddress'], 30),
              head(s['ordersThSpecialist'], 22),
              head(s['ordersThStatus'], 20),
              head(s['ordersThTime'], 20),
              head(s['ordersThSum'], 14, align: TextAlign.right),
            ],
          ),
        ),
        const Divider(height: 1),
        for (final o in items)
          InkWell(
            key: Key('order-${o.id}'),
            onTap: () => _open(o),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ZSpace.sm,
                vertical: 10,
              ),
              child: Row(
                children: [
                  cell(
                    o.orderNumber.isEmpty ? '—' : o.orderNumber,
                    14,
                    weight: FontWeight.w600,
                  ),
                  Expanded(
                    flex: 26,
                    child: Row(
                      children: [
                        const Icon(
                          Icons.build_outlined,
                          size: 17,
                          color: Color(0xFF7939E4),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            o.serviceTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                  cell(o.partnerName, 20),
                  Expanded(
                    flex: 30,
                    child: Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 15,
                          color: z.muted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            o.address,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 22,
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 13,
                          backgroundColor: const Color(0xFF7939E4)
                              .withValues(alpha: 0.14),
                          child: Text(
                            (o.specialistName ?? '').trim().isEmpty
                                ? '—'
                                : o.specialistName!.trim().substring(0, 1),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF7939E4),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            o.specialistName ?? '—',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 20,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ZStatusBadge(
                        kind: orderStatusKind(o.status),
                        label: orderStatusLabel(s, o.status),
                      ),
                    ),
                  ),
                  cell(_timeRange(o), 20),
                  cell(
                    _priceText(s, o),
                    14,
                    align: TextAlign.right,
                    weight: FontWeight.w600,
                  ),
                ],
              ),
            ),
          ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.only(top: ZSpace.sm),
          child: Text(
            '${s['ordersShown']}: ${items.length}',
            key: const Key('orders-shown'),
            style: t.bodySmall,
          ),
        ),
      ],
    );
  }

  void _open(ControlOrder o) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderDetailScreen(order: o, api: widget.api),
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
