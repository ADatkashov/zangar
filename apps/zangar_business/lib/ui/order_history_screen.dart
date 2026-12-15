import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_chrome.dart';
import 'estimate_detail_screen.dart';
import 'queue_screen.dart' show actorLabel, eventActionLabel, priceText;
import 'services_screen.dart' show formatPrice;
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
            child: Text(order.serviceTitle, key: const Key('history-service-title'), maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: ZSpace.sm),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (price != null)
                  Text(price, key: const Key('history-price'), maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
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

/// The order photo report (ref 27) as its own screen: the shared
/// [EvidencePhotos] list with fresh per-tap view URLs.
class OrderPhotosScreen extends StatelessWidget {
  const OrderPhotosScreen({super.key, required this.api, required this.order});
  final OrdersApi api;
  final Order order;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    String kind(String k) => s[switch (k) { 'before' => 'photoBefore', 'after' => 'photoAfter', _ => 'photoEvidence' }];
    return Scaffold(
      appBar: BizAppBar(title: Text(s['photosTitle'])),
      body: ListView(
        key: const Key('order-photos-screen'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          EvidencePhotos(
            key: ValueKey('photos-${order.id}'),
            load: () async => [for (final p in await api.photos(order.id)) EvidencePhoto(id: p.id, kindLabel: kind(p.kind), sizeBytes: p.sizeBytes)],
            viewUrl: (photoId) => api.photoViewUrl(order.id, photoId),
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
