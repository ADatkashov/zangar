import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_chrome.dart';
import 'estimate_detail_screen.dart';
import 'order_presentation.dart' show actorLabel, eventActionLabel, kindOf, priceText, statusLabel;
import 'price_format.dart' show formatPrice;
import 'strings.dart';

/// Full order chronology (ref 29): violet header + order card, a vertical
/// timeline built from the partner-visible events (titles and actor roles
/// only — subjects and details never reach the partner contract), then
/// navigation rows into the photo report, the estimate, reschedule changes
/// and comments.
class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key, required this.api, required this.order});
  final OrdersApi api;
  final Order order;

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  List<OrderEvent>? _events;
  List<OrderEstimate> _estimates = const [];
  int? _photoCount;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final events = await widget.api.events(widget.order.id);
      if (mounted) setState(() => _events = events);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
    try {
      final photos = await widget.api.photos(widget.order.id);
      if (mounted) setState(() => _photoCount = photos.length);
    } catch (_) {
      // the photos row keeps its label without a count
    }
    try {
      final estimates = await widget.api.estimates(widget.order.id);
      if (mounted) setState(() => _estimates = estimates);
    } catch (_) {
      // no estimate row without data
    }
  }

  OrderEstimate? get _targetEstimate {
    if (_estimates.isEmpty) return null;
    for (final e in _estimates) {
      if (e.status == EstimateStatus.approved) return e;
    }
    return _estimates.last;
  }

  Widget _orderCard(Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final order = widget.order;
    final price = priceText(s, order);
    final completed = order.status == OrderStatus.completed;
    return ZCard(
      key: const Key('history-order-card'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF), borderRadius: BorderRadius.circular(999)),
            child: const Icon(Icons.plumbing_outlined, color: Color(0xFF7025EF), size: 30),
          ),
          const SizedBox(width: ZSpace.md),
          Expanded(
            child: Text(order.serviceTitle, key: const Key('history-service-title'), maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: ZSpace.sm),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (price != null)
                  Text(price, key: const Key('history-price'), maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: ZSpace.xs),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: completed ? const Color(0xFFD9FBE7) : colors.skeleton, borderRadius: BorderRadius.circular(999)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (completed) ...[const Icon(Icons.check_circle, size: 14, color: Color(0xFF067647)), const SizedBox(width: 4)],
                    Flexible(
                      child: Text(
                        completed ? s['sCompleted'] : order.status == OrderStatus.pending ? s['declineNewPill'] : s['pickInWork'],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(color: completed ? const Color(0xFF067647) : colors.muted, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ]),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Ref-29 lifecycle titles; other actions keep the shared event labels.
  String _eventTitle(Strings s, OrderEvent e) => switch (e.action) {
        'create' => s['histCreated'],
        'confirm' => s['histAcceptedByCompany'],
        'assign' => s['histMasterAssigned'],
        'estimate_approved' => s['histEstimateAgreed'],
        'complete' => s['histWorkDone'],
        'completion_confirmed' => s['histCompletedTitle'],
        _ => eventActionLabel(s, e.action),
      };

  Widget _timeline(Strings s, List<OrderEvent> events) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final completed = widget.order.status == OrderStatus.completed;
    return ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['historyChronology'], style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: ZSpace.md),
          for (var i = 0; i < events.length; i++) ...[
            Container(
              decoration: BoxDecoration(
                color: completed && i == events.length - 1 ? const Color(0xFFEAF9F0) : null,
                borderRadius: BorderRadius.circular(12),
              ),
              padding: EdgeInsets.symmetric(horizontal: completed && i == events.length - 1 ? ZSpace.sm : 0, vertical: completed && i == events.length - 1 ? ZSpace.xs : 0),
              child: Row(
              key: Key('history-timeline-$i'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: completed && i == events.length - 1 ? const Color(0xFF22C55E) : const Color(0xFF7025EF)),
                      child: const Icon(Icons.check, size: 16, color: Colors.white),
                    ),
                    if (i < events.length - 1) Container(width: 2, height: 34, color: const Color(0xFF7025EF).withValues(alpha: 0.35)),
                  ],
                ),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_eventTitle(s, events[i]), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      Text(actorLabel(s, events[i].actorRole), style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
                    ],
                  ),
                ),
                const SizedBox(width: ZSpace.sm),
                Text(formatDayTime(s, events[i].at), style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
              ],
              ),
            ),
            if (i < events.length - 1) const SizedBox(height: ZSpace.xs),
          ],
        ],
      ),
    );
  }

  Widget _navRow(Strings s, {required Key key, required IconData icon, required String label, required VoidCallback onTap}) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: Material(
        color: colors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: colors.outline.withValues(alpha: 0.6))),
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF), borderRadius: BorderRadius.circular(999)),
                  child: Icon(icon, color: const Color(0xFF7025EF), size: 20),
                ),
                const SizedBox(width: ZSpace.sm),
                Expanded(child: Text(label, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                Icon(Icons.chevron_right, color: colors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showChanges(Strings s, List<OrderEvent> changes) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('history-changes-dialog'),
        title: Text(s['historyChangesRow'].split(' (').first),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final e in changes)
                ListTile(
                  dense: true,
                  title: Text('${eventActionLabel(s, e.action)} · ${actorLabel(s, e.actorRole)}'),
                  trailing: Text(formatDayTime(s, e.at)),
                ),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(s['close']))],
      ),
    );
  }

  Future<void> _showComments(Strings s) async {
    final note = widget.order.note?.trim() ?? '';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('history-comments-dialog'),
        title: Text(s['historyCommentsRow']),
        content: Text(note.isEmpty ? s['historyNoComments'] : note),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(s['close']))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final order = widget.order;
    final events = _events;
    final changes = [for (final e in events ?? const <OrderEvent>[]) if (e.action == 'reschedule') e];
    final target = _targetEstimate;
    return Scaffold(
      appBar: BizAppBar(
        title: Text(s['historyTitle']),
        subtitle: order.orderNumber.isEmpty ? null : '${s['orderWord']} №${order.orderNumber}',
      ),
      body: _failed && events == null
          ? ZErrorState(key: const Key('history-screen-error'), title: s['historyFailed'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load)
          : ListView(
              key: const Key('order-history-screen'),
              padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.lg),
              children: [
                _orderCard(s),
                const SizedBox(height: ZSpace.md),
                if (events == null)
                  const ZSkeleton(key: Key('history-loading'), height: 160)
                else if (events.isEmpty)
                  Text(s['historyEmpty'], key: const Key('history-empty'), style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted))
                else
                  _timeline(s, events),
                const SizedBox(height: ZSpace.md),
                if (_photoCount != null)
                  _navRow(
                    s,
                    key: const Key('history-photos-row'),
                    icon: Icons.photo_library_outlined,
                    label: s['historyPhotosRow'].replaceAll('{count}', '$_photoCount'),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => OrderPhotosScreen(api: widget.api, order: order)),
                    ),
                  ),
                if (target != null)
                  _navRow(
                    s,
                    key: const Key('history-estimate-row'),
                    icon: Icons.description_outlined,
                    label: s['historyEstimateRow'].replaceAll('{amount}', formatPrice(target.amountTenge)),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => EstimateDetailScreen(api: widget.api, order: order, estimate: target)),
                    ),
                  ),
                if (changes.isNotEmpty)
                  _navRow(
                    s,
                    key: const Key('history-changes-row'),
                    icon: Icons.swap_horiz,
                    label: s['historyChangesRow'].replaceAll('{count}', '${changes.length}'),
                    onTap: () => _showChanges(s, changes),
                  ),
                _navRow(
                  s,
                  key: const Key('history-comments-row'),
                  icon: Icons.chat_bubble_outline,
                  label: s['historyCommentsRow'],
                  onTap: () => _showComments(s),
                ),
              ],
            ),
    );
  }
}

/// The order photo report (ref 27): order card, До/После segmented tabs
/// (they scroll to their section), grouped photo grids with fresh view
/// URLs, the uploaded-by-specialist note and the report history row.
/// The specialist free-text comment has no partner field, so no such row
/// is fabricated (mock-only content).
class OrderPhotosScreen extends StatefulWidget {
  const OrderPhotosScreen({super.key, required this.api, required this.order});
  final OrdersApi api;
  final Order order;

  @override
  State<OrderPhotosScreen> createState() => _OrderPhotosScreenState();
}

class _OrderPhotosScreenState extends State<OrderPhotosScreen> {
  List<OrderPhoto>? _photos;
  bool _failed = false;
  String _tab = 'before';
  final _beforeKey = GlobalKey();
  final _afterKey = GlobalKey();
  final Map<String, Future<String>> _thumbFutures = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final photos = await widget.api.photos(widget.order.id);
      if (mounted) setState(() => _photos = photos);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<String> _thumbUrl(String photoId) => _thumbFutures.putIfAbsent(
        photoId,
        () => widget.api.photoViewUrl(widget.order.id, photoId),
      );

  Future<void> _openPhoto(OrderPhoto photo) async {
    final s = Strings.of(context);
    String? url;
    try {
      url = await widget.api.photoViewUrl(widget.order.id, photo.id);
    } catch (_) {
      url = null;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('report-photo-dialog'),
        contentPadding: EdgeInsets.zero,
        content: url == null
            ? Padding(padding: const EdgeInsets.all(ZSpace.md), child: Text(s['photoViewFailed']))
            : InteractiveViewer(
                child: Image.network(
                  url,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stack) => Padding(
                    padding: const EdgeInsets.all(ZSpace.md),
                    child: Text(s['photoViewFailed']),
                  ),
                ),
              ),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(s['close']))],
      ),
    );
  }

  Future<void> _history(Strings s) async {
    List<OrderEvent> events = const [];
    try {
      events = [
        for (final e in await widget.api.events(widget.order.id))
          if (e.action.contains('photo') || e.action == 'complete') e,
      ];
    } catch (_) {
      events = const [];
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('report-history-dialog'),
        title: Text(s['photoHistoryRow']),
        content: SizedBox(
          width: double.maxFinite,
          child: events.isEmpty
              ? Text(s['historyEmpty'], style: Theme.of(dialogContext).textTheme.bodyMedium?.copyWith(color: ZangarColors.of(dialogContext).muted))
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final e in events)
                      ListTile(
                        dense: true,
                        title: Text('${eventActionLabel(s, e.action)} · ${actorLabel(s, e.actorRole)}'),
                        trailing: Text(formatDayTime(s, e.at)),
                      ),
                  ],
                ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(s['close']))],
      ),
    );
  }

  Widget _orderCard(Strings s) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final order = widget.order;
    final price = priceText(s, order);
    final completed = order.status == OrderStatus.completed;
    return ZCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF), borderRadius: BorderRadius.circular(999)),
            child: const Icon(Icons.plumbing_outlined, color: Color(0xFF7025EF), size: 30),
          ),
          const SizedBox(width: ZSpace.md),
          Expanded(
            child: Text(order.serviceTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: ZSpace.sm),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (price != null)
                  Text(price, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: ZSpace.xs),
                ZStatusBadge(
                  kind: kindOf(order.status),
                  label: completed ? s['workDonePill'] : statusLabel(s, order.status),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _thumb(OrderPhoto photo) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      key: Key('report-photo-${photo.id}'),
      color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openPhoto(photo),
        child: Stack(
          children: [
            Positioned.fill(
              child: FutureBuilder<String>(
                future: _thumbUrl(photo.id),
                builder: (context, snap) {
                  final url = snap.data;
                  if (snap.hasError) {
                    return const Center(
                      child: Icon(Icons.broken_image_outlined, color: Color(0xFF7025EF), size: 28),
                    );
                  }
                  if (url == null) {
                    return const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)));
                  }
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.network(
                      url,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stack) => const Center(
                        child: Icon(Icons.broken_image_outlined, color: Color(0xFF7025EF), size: 28),
                      ),
                    ),
                  );
                },
              ),
            ),
            Positioned(
              right: 6,
              bottom: 6,
              child: Container(
                width: 26,
                height: 26,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: const Icon(Icons.search, size: 15, color: Color(0xFF7025EF)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(Strings s, String title, List<OrderPhoto> photos, GlobalKey sectionKey) {
    final theme = Theme.of(context);
    return Column(
      key: sectionKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: ZSpace.sm),
        ZCard(
          child: photos.isEmpty
              ? Text(s['photosEmpty'], style: theme.textTheme.bodyMedium?.copyWith(color: ZangarColors.of(context).muted))
              : GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: ZSpace.sm,
                    mainAxisSpacing: ZSpace.sm,
                    childAspectRatio: 0.92,
                  ),
                  itemCount: photos.length,
                  itemBuilder: (context, i) => _thumb(photos[i]),
                ),
        ),
      ],
    );
  }

  void _jump(String tab, GlobalKey sectionKey) {
    setState(() => _tab = tab);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = sectionKey.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0.05);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = theme.brightness == Brightness.dark;
    final order = widget.order;
    final photos = _photos;
    final before = [for (final p in photos ?? const <OrderPhoto>[]) if (p.kind == 'before') p];
    final after = [for (final p in photos ?? const <OrderPhoto>[]) if (p.kind == 'after') p];
    Widget seg(String tab, String label, Key key, VoidCallback onTap) {
      final selected = _tab == tab;
      return Expanded(
        child: Material(
          color: selected ? const Color(0xFF7025EF) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            key: key,
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: selected ? Colors.white : colors.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: BizAppBar(
        title: Text(s['photoReportTitle']),
        subtitle: order.orderNumber.isEmpty ? null : '${s['orderWord']} №${order.orderNumber}',
      ),
      body: _failed && photos == null
          ? ZErrorState(key: const Key('report-photos-error'), title: s['photosError'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load)
          : ListView(
              key: const Key('order-photos-screen'),
              padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.lg),
              children: [
                _orderCard(s),
                const SizedBox(height: ZSpace.md),
                Text(s['photoMasterTitle'], style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: ZSpace.sm),
                if (photos == null)
                  const ZSkeleton(key: Key('report-photos-loading'), height: 220)
                else ...[
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        seg('before', '${s['photoBeforeTab']} (${before.length})', const Key('report-tab-before'), () => _jump('before', _beforeKey)),
                        seg('after', '${s['photoAfterTab']} (${after.length})', const Key('report-tab-after'), () => _jump('after', _afterKey)),
                      ],
                    ),
                  ),
                  const SizedBox(height: ZSpace.md),
                  _section(s, '${s['photoBeforeTab']} (${before.length})', before, _beforeKey),
                  const SizedBox(height: ZSpace.md),
                  _section(s, '${s['photoAfterTab']} (${after.length})', after, _afterKey),
                  if (photos.isNotEmpty) ...[
                    const SizedBox(height: ZSpace.md),
                    Container(
                      padding: const EdgeInsets.all(ZSpace.md),
                      decoration: BoxDecoration(
                        color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.info_outline, color: Color(0xFF7025EF), size: 22),
                          const SizedBox(width: ZSpace.sm),
                          Expanded(child: Text(s['photoUploadedNote'], style: theme.textTheme.bodyMedium)),
                        ],
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: ZSpace.md),
                Material(
                  color: colors.card,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: colors.outline.withValues(alpha: 0.6))),
                  child: InkWell(
                    key: const Key('report-history-row'),
                    borderRadius: BorderRadius.circular(16),
                    onTap: photos == null ? null : () => _history(s),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 14),
                      child: Row(
                        children: [
                          const Icon(Icons.schedule_outlined, color: Color(0xFF7025EF), size: 22),
                          const SizedBox(width: ZSpace.sm),
                          Expanded(child: Text(s['photoHistoryRow'], style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                          Icon(Icons.chevron_right, color: colors.muted),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
