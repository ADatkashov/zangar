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
  bool _mapView = false;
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
            padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.xs),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ChoiceChip(
                    key: const Key('ord-view-list'),
                    label: Text(s['ordViewList']),
                    selected: !_mapView,
                    onSelected: (_) => setState(() => _mapView = false),
                  ),
                  const SizedBox(width: ZSpace.xs),
                  ChoiceChip(
                    key: const Key('ord-view-map'),
                    label: Text(s['ordViewMap']),
                    selected: _mapView,
                    onSelected: (_) => setState(() => _mapView = true),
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
                : _mapView
                ? _mapBody(s, visible)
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

  /// Active-orders map (slot 047, ref-063 composition): the same fetched list on the
  /// KUNDE map — only orders carrying a customer point get a marker. Routes/ETA and
  /// the client column are not faked (no such control data).
  Widget _mapBody(Strings s, List<ControlOrder> items) {
    final t = Theme.of(context).textTheme;
    final points = [for (final o in items) if (o.hasMapPoint) o];
    if (points.isEmpty) {
      return ZEmptyState(key: const Key('ord-map-empty'), title: s['ordMapNoPoints']);
    }
    final center = GeoPoint(
      points.fold<double>(0, (sum, o) => sum + o.latitude!) / points.length,
      points.fold<double>(0, (sum, o) => sum + o.longitude!) / points.length,
    );
    return ListView(
      key: const Key('ord-map-scroll'),
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.xl),
      children: [
        Text('${s['ordMapTitle']} (${points.length})', key: const Key('ord-map-title'), style: t.titleMedium),
        const SizedBox(height: ZSpace.sm),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 360,
            child: KundeMapView(
              key: const Key('ord-map-view'),
              config: MapsConfig.fromEnvironment(language: s.lang),
              initialCenter: center,
              initialZoom: 12,
              dark: Theme.of(context).brightness == Brightness.dark,
              onReady: (controller) => controller.markers.setAll([
                for (final o in points)
                  MapMarker(id: o.id, point: GeoPoint(o.latitude!, o.longitude!), color: MapMarker.destination),
              ]),
            ),
          ),
        ),
        const SizedBox(height: ZSpace.md),
        for (final o in points)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ZCard(
              key: Key('ord-map-item-${o.id}'),
              onTap: () => _open(o),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          o.orderNumber.isNotEmpty ? '${o.orderNumber} · ${o.serviceTitle}' : o.serviceTitle,
                          style: t.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(o.address, style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Flexible(
                    child: ZStatusBadge(kind: orderStatusKind(o.status), label: orderStatusLabel(s, o.status)),
                  ),
                ],
              ),
            ),
          ),
      ],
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
  static const _tabs = <(String, String)>[
    ('overview', 'odTabOverview'),
    ('estimate', 'odTabEstimate'),
    ('specialist', 'odTabSpecialist'),
    ('photos', 'odTabPhotos'),
    ('messages', 'odTabMessages'),
    ('statuses', 'odTabStatuses'),
    ('payment', 'odTabPayment'),
  ];

  List<AuditEvent>? _events;
  List<ControlEstimate>? _estimates;
  bool _failed = false;
  bool _estimatesFailed = false;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _loadEstimates();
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

  Future<void> _loadEstimates() async {
    setState(() => _estimatesFailed = false);
    try {
      final e = await widget.api.estimates(widget.order.id);
      if (mounted) setState(() => _estimates = e);
    } catch (_) {
      if (mounted) setState(() => _estimatesFailed = true);
    }
  }

  String _money(int amount) {
    final digits = '$amount';
    final grouped = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) grouped.write(' ');
      grouped.write(digits[i]);
    }
    return '$grouped ₸';
  }

  String _priceText(Strings s, ControlOrder o) {
    final amount = o.priceFrom;
    if (amount == null) return '—';
    final symbol = (o.currency ?? 'KZT') == 'KZT' ? '₸' : o.currency!;
    final grouped = () {
      final digits = '$amount';
      final buf = StringBuffer();
      for (var i = 0; i < digits.length; i++) {
        if (i > 0 && (digits.length - i) % 3 == 0) buf.write(' ');
        buf.write(digits[i]);
      }
      return '$buf';
    }();
    return switch (o.priceType) {
      'fixed' => '$grouped $symbol',
      'from' => '${s['priceFromPrefix']} $grouped $symbol',
      _ => '—',
    };
  }

  String _timeRange(Strings s, ControlOrder o) {
    String p(int n) => n.toString().padLeft(2, '0');
    final mins = o.slotMinutes;
    if (mins == null || mins <= 0) return _when(s, o.slot);
    final end = o.slot.add(Duration(minutes: mins));
    final day =
        o.slot.year == DateTime.now().year &&
            o.slot.month == DateTime.now().month &&
            o.slot.day == DateTime.now().day
        ? s['todayWord']
        : '${p(o.slot.day)}.${p(o.slot.month)}.${o.slot.year}';
    return '$day, ${p(o.slot.hour)}:${p(o.slot.minute)} – ${p(end.hour)}:${p(end.minute)}';
  }

  String _duration(Strings s, int? mins) {
    if (mins == null || mins <= 0) return '—';
    final h = mins ~/ 60;
    final m = mins % 60;
    return switch (s.lang) {
      'kk' => m == 0 ? '≈ $h сағ' : '≈ $h сағ $m мин',
      'en' => m == 0 ? '≈ $h ${h == 1 ? 'hour' : 'hours'}' : '≈ $h h $m min',
      _ => m == 0 ? '≈ $h ч' : '≈ $h ч $m мин',
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final o = widget.order;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          o.orderNumber.isEmpty
              ? s['orderDetails']
              : '${s['orderDetails']} ${o.orderNumber}',
        ),
        actions: [
          IconButton(
            key: const Key('detail-refresh'),
            icon: const Icon(Icons.refresh),
            tooltip: s['refresh'],
            onPressed: () {
              _load();
              _loadEstimates();
            },
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _summaryStrip(s, o),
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
                  for (var i = 0; i < _tabs.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: ZSpace.xs),
                      child: ChoiceChip(
                        key: Key('tab-${_tabs[i].$1}'),
                        label: Text(s[_tabs[i].$2]),
                        selected: _tab == i,
                        onSelected: (_) => setState(() => _tab = i),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(child: _tabContent(s, o)),
        ],
      ),
    );
  }

  Widget _summaryStrip(Strings s, ControlOrder o) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
      child: ZCard(
        key: const Key('detail-summary'),
        child: Wrap(
          spacing: ZSpace.lg,
          runSpacing: ZSpace.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  o.orderNumber.isEmpty ? o.serviceTitle : o.orderNumber,
                  style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                Text(
                  '${s['odCreated']}: ${_when(s, o.createdAt)}',
                  style: t.bodySmall?.copyWith(color: z.muted),
                ),
              ],
            ),
            ZStatusBadge(
              kind: orderStatusKind(o.status),
              label: orderStatusLabel(s, o.status),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s['odSum'], style: t.bodySmall?.copyWith(color: z.muted)),
                Text(
                  _priceText(s, o),
                  style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s['odCompany'],
                  style: t.bodySmall?.copyWith(color: z.muted),
                ),
                Text(o.partnerName, style: t.bodyMedium),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabContent(Strings s, ControlOrder o) => switch (_tabs[_tab].$1) {
    'estimate' => _estimateTab(s, o),
    'specialist' => _specialistTab(s, o),
    'photos' => _photosTab(s, o),
    'messages' => ZStateView(
      key: const Key('messages-blocked'),
      icon: Icons.chat_bubble_outline,
      title: s['odTabMessages'],
      message: s['odMessagesBlocked'],
    ),
    'statuses' => _statusesTab(s, o),
    'payment' => _paymentTab(s, o),
    _ => _overviewTab(s, o),
  };

  Widget _sectionTitle(IconData icon, String title) {
    final t = Theme.of(context).textTheme;
    return Row(
      children: [
        Icon(icon, size: 19, color: const Color(0xFF7939E4)),
        const SizedBox(width: ZSpace.xs),
        Expanded(child: Text(title, style: t.titleSmall)),
      ],
    );
  }

  Widget _overviewTab(Strings s, ControlOrder o) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final addressCard = ZCard(
      key: const Key('detail-address'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(Icons.location_on_outlined, s['odAddress']),
          const SizedBox(height: ZSpace.sm),
          Text(o.address, style: t.bodyLarge),
          if (o.hasMapPoint) ...[
            const SizedBox(height: ZSpace.md),
            _ControlOrderMap(order: o),
          ],
        ],
      ),
    );
    final serviceCard = ZCard(
      key: const Key('detail-service'),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFF7939E4).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.build_outlined,
              color: Color(0xFF7939E4),
              size: 26,
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  o.serviceTitle,
                  style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  o.partnerName,
                  style: t.bodySmall?.copyWith(color: z.muted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Text(
            _priceText(s, o),
            style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
    final specialistCard = ZCard(
      key: const Key('detail-specialist-mini'),
      child: Row(
        children: [
          CircleAvatar(
            radius: 21,
            backgroundColor: const Color(0xFF7939E4).withValues(alpha: 0.14),
            child: Text(
              (o.specialistName ?? '').trim().isEmpty
                  ? '—'
                  : o.specialistName!.trim().substring(0, 1),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Color(0xFF7939E4),
              ),
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s['odAssignedSpec'],
                  style: t.bodySmall?.copyWith(color: z.muted),
                ),
                Text(
                  o.specialistName ?? s['noSpecialist'],
                  style: t.titleSmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final stepperCard = ZCard(
      key: const Key('detail-stepper'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(Icons.timeline, s['odTabStatuses']),
          const SizedBox(height: ZSpace.md),
          _stepper(s, o),
        ],
      ),
    );
    final factsCard = ZCard(
      key: const Key('detail-facts'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _fact(Icons.calendar_month_outlined, s['odWhen'], _timeRange(s, o)),
          _fact(
            Icons.schedule_outlined,
            s['odDuration'],
            _duration(s, o.slotMinutes),
          ),
          _fact(Icons.payments_outlined, s['odCost'], _priceText(s, o)),
          _fact(Icons.business_outlined, s['odCompany'], o.partnerName),
          Padding(
            padding: const EdgeInsets.only(top: ZSpace.sm),
            child: Row(
              children: [
                const Icon(
                  Icons.flag_outlined,
                  size: 19,
                  color: Color(0xFF7939E4),
                ),
                const SizedBox(width: ZSpace.sm),
                Expanded(
                  child: Text(
                    s['odTabStatuses'],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodyMedium?.copyWith(color: z.muted),
                  ),
                ),
                ZStatusBadge(
                  kind: orderStatusKind(o.status),
                  label: orderStatusLabel(s, o.status),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return ListView(
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        LayoutBuilder(
          builder: (context, bounds) {
            if (bounds.maxWidth < 900) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  stepperCard,
                  const SizedBox(height: ZSpace.md),
                  addressCard,
                  const SizedBox(height: ZSpace.md),
                  serviceCard,
                  const SizedBox(height: ZSpace.md),
                  specialistCard,
                  const SizedBox(height: ZSpace.md),
                  factsCard,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      addressCard,
                      const SizedBox(height: ZSpace.md),
                      serviceCard,
                      const SizedBox(height: ZSpace.md),
                      specialistCard,
                    ],
                  ),
                ),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  flex: 7,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      stepperCard,
                      const SizedBox(height: ZSpace.md),
                      factsCard,
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _fact(IconData icon, String label, String value) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: const Color(0xFF7939E4)),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Text(label, style: t.bodyMedium?.copyWith(color: z.muted)),
          ),
          Flexible(
            child: Text(
              value,
              style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }

  /// Ref 016 stepper derived from the audit events (times stay empty until the event exists).
  Widget _stepper(Strings s, ControlOrder o) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final events = _events ?? const <AuditEvent>[];
    DateTime? firstAt(Set<String> statuses) {
      for (final e in events) {
        if (statuses.contains(e.toStatus)) return e.at;
      }
      return null;
    }

    final steps = <(String, DateTime?, bool)>[
      (s['odCreated'], o.createdAt, true),
      (
        orderStatusLabel(s, 'assigned'),
        firstAt({'assigned'}),
        firstAt({
              'assigned',
              'accepted',
              'en_route',
              'arrived',
              'in_progress',
              'completed',
            }) !=
            null,
      ),
      (
        orderStatusLabel(s, 'in_progress'),
        firstAt({'accepted', 'en_route', 'arrived', 'in_progress'}),
        firstAt({
              'accepted',
              'en_route',
              'arrived',
              'in_progress',
              'completed',
            }) !=
            null,
      ),
      (
        orderStatusLabel(s, 'completed'),
        firstAt({'completed'}),
        o.status == 'completed',
      ),
    ];
    final currentIndex = o.status == 'completed'
        ? 3
        : const {
            'accepted',
            'en_route',
            'arrived',
            'in_progress',
          }.contains(o.status)
        ? 2
        : const {'assigned'}.contains(o.status)
        ? 1
        : 0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          Expanded(
            child: Column(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < currentIndex || steps[i].$2 != null
                        ? const Color(0xFF7939E4)
                        : Colors.transparent,
                    border: Border.all(
                      color: i <= currentIndex
                          ? const Color(0xFF7939E4)
                          : z.outline,
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    i < currentIndex ||
                            (i == currentIndex && steps[i].$2 != null)
                        ? Icons.check
                        : (i == currentIndex
                              ? Icons.play_arrow
                              : Icons.circle_outlined),
                    size: 16,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  steps[i].$1,
                  textAlign: TextAlign.center,
                  style: t.bodySmall?.copyWith(
                    fontWeight: i == currentIndex
                        ? FontWeight.w700
                        : FontWeight.normal,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (steps[i].$2 != null)
                  Text(
                    '${steps[i].$2!.day.toString().padLeft(2, '0')}.${steps[i].$2!.month.toString().padLeft(2, '0')}, ${steps[i].$2!.hour.toString().padLeft(2, '0')}:${steps[i].$2!.minute.toString().padLeft(2, '0')}',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodySmall?.copyWith(color: z.muted),
                  ),
              ],
            ),
          ),
          if (i < steps.length - 1)
            Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.only(top: 14),
                color: i < currentIndex ? const Color(0xFF7939E4) : z.outline,
              ),
            ),
        ],
      ],
    );
  }

  Widget _specialistTab(Strings s, ControlOrder o) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView(
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        ZCard(
          key: const Key('detail-specialist'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sectionTitle(Icons.person_outline, s['odAssignedSpec']),
              const SizedBox(height: ZSpace.md),
              Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: const Color(0xFF7939E4)
                        .withValues(alpha: 0.14),
                    child: Text(
                      (o.specialistName ?? '').trim().isEmpty
                          ? '—'
                          : o.specialistName!.trim().substring(0, 1),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF7939E4),
                      ),
                    ),
                  ),
                  const SizedBox(width: ZSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          o.specialistName ?? s['noSpecialist'],
                          style: t.titleMedium,
                        ),
                        Text(
                          '${s['odCompany']}: ${o.partnerName}',
                          style: t.bodyMedium?.copyWith(color: z.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.sm),
              Text(
                '${s['odTabStatuses']}: ${orderStatusLabel(s, o.status)}',
                style: t.bodyMedium,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _photosTab(Strings s, ControlOrder o) {
    String kind(String k) =>
        s[switch (k) {
          'before' => 'photoBefore',
          'after' => 'photoAfter',
          _ => 'photoEvidence',
        }];
    return ListView(
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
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
    );
  }

  Widget _statusesTab(Strings s, ControlOrder o) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final events = _events;
    if (_failed) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(
            s['historyFailed'],
            key: const Key('history-failed'),
            style: t.bodyMedium?.copyWith(color: z.danger),
          ),
          TextButton(onPressed: _load, child: Text(s['retry'])),
        ],
      );
    }
    if (events == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: const [ZSkeleton(key: Key('history-loading'), height: 96)],
      );
    }
    return ListView(
      key: const Key('detail-statuses'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        for (var i = 0; i < events.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.sm),
            child: ZCard(
              key: Key('event-$i'),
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
      ],
    );
  }

  static String _tenge(int v) {
    final digits = v.abs().toString();
    final buf = StringBuffer(v < 0 ? '-' : '');
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(' ');
      buf.write(digits[i]);
    }
    return '$buf ₸';
  }

  /// Payment tab (slot 048): the order's latest intent settlement from the server —
  /// amounts are never computed client-side. No intent means an honest empty state.
  Widget _paymentTab(Strings s, ControlOrder o) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final intentId = o.paymentIntentId;
    if (intentId == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          ZEmptyState(key: const Key('pay-none'), title: s['payNone']),
        ],
      );
    }
    Widget fact(String label, String value) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              Expanded(child: Text(label, style: t.bodyMedium?.copyWith(color: z.muted))),
              Flexible(child: Text(value, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600), textAlign: TextAlign.end)),
            ],
          ),
        );
    String kindLabel(String kind) => switch (kind) {
          'partner_payable' => s['payKindPartner'],
          'platform_commission' => s['payKindCommission'],
          'partner_clawback' => s['payKindClawback'],
          _ => kind,
        };
    return FutureBuilder<OrderSettlement>(
      future: widget.api.settlement(intentId),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return ListView(
            padding: const EdgeInsets.all(ZSpace.md),
            children: const [ZSkeleton(key: Key('pay-loading'), height: 160)],
          );
        }
        final st = snapshot.data;
        if (snapshot.hasError || st == null) {
          return ListView(
            padding: const EdgeInsets.all(ZSpace.md),
            children: [
              ZStateView(
                key: const Key('pay-failed'),
                icon: Icons.cloud_off_outlined,
                title: s['dirFailed'],
                actionLabel: s['retry'],
                onAction: () => setState(() {}),
              ),
            ],
          );
        }
        final statusKind = switch (st.status) {
          'succeeded' => ZStatusKind.success,
          'failed' || 'cancelled' => ZStatusKind.declined,
          'refunded' || 'partially_refunded' => ZStatusKind.pending,
          _ => ZStatusKind.confirmed,
        };
        return ListView(
          key: const Key('pay-body'),
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            ZCard(
              key: const Key('pay-summary'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _sectionTitle(Icons.payments_outlined, s['odTabPayment']),
                  const SizedBox(height: ZSpace.sm),
                  Row(
                    children: [
                      Expanded(child: Text(s['payStatus'], style: t.bodyMedium?.copyWith(color: z.muted))),
                      Flexible(child: ZStatusBadge(kind: statusKind, label: paymentStatusLabel(s, st.status))),
                    ],
                  ),
                  const SizedBox(height: ZSpace.xs),
                  fact(s['payAmount'], _tenge(st.amountTenge)),
                  fact(s['payCommission'], _tenge(st.commissionTenge)),
                  fact(s['payRefunded'], _tenge(st.refundedTenge)),
                  const Divider(height: 16),
                  fact(s['payPartnerPayable'], _tenge(st.partnerPayableTenge)),
                  fact(s['payPlatform'], _tenge(st.platformCommissionTenge)),
                  fact(s['payProvider'], st.provider),
                ],
              ),
            ),
            if (st.entries.isNotEmpty) ...[
              const SizedBox(height: ZSpace.md),
              ZCard(
                key: const Key('pay-entries'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _sectionTitle(Icons.receipt_long_outlined, s['payEntries']),
                    const SizedBox(height: ZSpace.sm),
                    for (final e in st.entries)
                      Padding(
                        key: Key('pay-entry-${e.kind}-${e.amountTenge}'),
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                e.createdAt == null ? kindLabel(e.kind) : '${kindLabel(e.kind)} · ${formatWhen(s.lang, e.createdAt!)}',
                                style: t.bodyMedium,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Flexible(child: Text(_tenge(e.amountTenge), style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600), textAlign: TextAlign.end)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _estimateTab(Strings s, ControlOrder o) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    if (_estimatesFailed && _estimates == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          ZStateView(
            key: const Key('estimates-failed'),
            icon: Icons.cloud_off_outlined,
            title: s['dirFailed'],
            actionLabel: s['retry'],
            onAction: _loadEstimates,
          ),
        ],
      );
    }
    final estimates = _estimates;
    if (estimates == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: const [ZSkeleton(key: Key('estimates-loading'), height: 160)],
      );
    }
    ControlEstimate? latestOfKind(String kind) {
      ControlEstimate? found;
      for (final e in estimates) {
        if (e.kind == kind) found = e;
      }
      return found;
    }

    final base = latestOfKind('estimate');
    final extra = latestOfKind('extra');
    if (base == null && extra == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          ZEmptyState(
            key: const Key('estimates-empty'),
            title: s['odEstimateNone'],
          ),
        ],
      );
    }
    final materials = [
      for (final e in [base, extra])
        if (e != null) ...[
          for (final l in e.lines)
            if (l.kind == 'material') l.lineTotalTenge,
        ],
    ].fold<int>(0, (a, b) => a + b);
    final grand = (base?.amountTenge ?? 0) + (extra?.amountTenge ?? 0);
    final latest = [...estimates]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final head = latest.isEmpty ? null : latest.first;

    Widget linesCard(String title, ControlEstimate e, bool withChecks) {
      return ZCard(
        key: Key('estimate-${e.kind}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: t.titleMedium),
            const SizedBox(height: ZSpace.sm),
            if (e.lines.isEmpty)
              Text(e.title, style: t.bodyMedium)
            else
              for (var i = 0; i < e.lines.length; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      if (withChecks)
                        Icon(
                          e.status == 'approved'
                              ? Icons.check_box
                              : Icons.check_box_outline_blank,
                          size: 19,
                          color: e.status == 'approved'
                              ? const Color(0xFF7939E4)
                              : z.muted,
                        )
                      else
                        SizedBox(
                          width: 30,
                          child: Text(
                            '${i + 1}',
                            style: t.bodySmall?.copyWith(color: z.muted),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      const SizedBox(width: ZSpace.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              e.lines[i].title,
                              style: t.bodyMedium,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${e.lines[i].qty} ${e.lines[i].unit} · ${_money(e.lines[i].unitPriceTenge)}',
                              style: t.bodySmall?.copyWith(color: z.muted),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        _money(e.lines[i].lineTotalTenge),
                        style: t.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (i < e.lines.length - 1) const Divider(height: 1),
              ],
          ],
        ),
      );
    }

    final summary = ZCard(
      key: const Key('estimate-summary'),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFF7939E4).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.build_outlined,
              color: Color(0xFF7939E4),
              size: 26,
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  o.serviceTitle,
                  style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  o.orderNumber.isEmpty
                      ? o.partnerName
                      : '${o.orderNumber} · ${o.partnerName}',
                  style: t.bodySmall?.copyWith(color: z.muted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${_timeRange(s, o)} · ${o.address}',
                  style: t.bodySmall?.copyWith(color: z.muted),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final totalCard = ZCard(
      key: const Key('estimate-total-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['odEstimateTotal'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          if (base != null)
            _totalRow(s['odEstimateBase'], _money(base.amountTenge)),
          if (extra != null)
            _totalRow(s['odEstimateExtra'], _money(extra.amountTenge)),
          _totalRow(s['odEstimateMaterials'], _money(materials)),
          const SizedBox(height: ZSpace.sm),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: ZSpace.sm,
              vertical: ZSpace.sm,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFF7939E4).withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(s['odEstimateGrand'], style: t.titleSmall),
                ),
                Text(
                  _money(grand),
                  style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final statusCard = ZCard(
      key: const Key('estimate-status-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['odEstimateStatus'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          if (head != null) ...[
            ZStatusBadge(
              kind: head.status == 'approved'
                  ? ZStatusKind.success
                  : head.status == 'rejected'
                  ? ZStatusKind.declined
                  : ZStatusKind.pending,
              label: s['est_${head.status}'],
            ),
            const SizedBox(height: ZSpace.xs),
            Text(
              _when(s, head.decidedAt ?? head.createdAt),
              style: t.bodySmall?.copyWith(color: z.muted),
            ),
          ],
        ],
      ),
    );
    return ListView(
      key: const Key('detail-estimate'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        LayoutBuilder(
          builder: (context, bounds) {
            if (bounds.maxWidth < 900) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  summary,
                  const SizedBox(height: ZSpace.md),
                  if (base != null) linesCard(s['odWorks'], base, false),
                  if (base != null && extra != null)
                    const SizedBox(height: ZSpace.md),
                  if (extra != null) linesCard(s['odExtraWorks'], extra, true),
                  const SizedBox(height: ZSpace.md),
                  totalCard,
                  const SizedBox(height: ZSpace.md),
                  statusCard,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 7,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      summary,
                      const SizedBox(height: ZSpace.md),
                      if (base != null) linesCard(s['odWorks'], base, false),
                      if (base != null && extra != null)
                        const SizedBox(height: ZSpace.md),
                      if (extra != null)
                        linesCard(s['odExtraWorks'], extra, true),
                    ],
                  ),
                ),
                const SizedBox(width: ZSpace.md),
                SizedBox(
                  width: 320,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      totalCard,
                      const SizedBox(height: ZSpace.md),
                      statusCard,
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _totalRow(String label, String value) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: t.bodyMedium?.copyWith(color: z.muted)),
          ),
          Text(
            value,
            style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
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
