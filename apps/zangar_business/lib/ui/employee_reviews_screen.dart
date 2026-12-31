import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_chrome.dart';
import 'biz_colors.dart';
import 'order_screen.dart';
import 'specialist_presentation.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';
import 'reviews_incomplete_notice.dart';

typedef _ReviewRow = ({Order order, OrderReview review});

/// Ratings and reviews of one specialist (ref 55): identity card with the average over
/// the reviews the partner contract actually returns for that specialist's completed
/// orders, a star-distribution breakdown computed from exactly those rows, a service
/// filter, and the review cards. The partner review carries no customer identity and
/// no photos, so cards show the service and date instead of a customer name/photo row;
/// nothing is invented.
class EmployeeReviewsScreen extends StatefulWidget {
  const EmployeeReviewsScreen({super.key, required this.api, required this.specialist});

  final OrdersApi api;
  final Specialist specialist;

  @override
  State<EmployeeReviewsScreen> createState() => _EmployeeReviewsScreenState();
}

class _EmployeeReviewsScreenState extends State<EmployeeReviewsScreen> with LiveReload<EmployeeReviewsScreen> {
  List<_ReviewRow>? _rows;
  Object? _error;
  bool _loading = true;
  /// Orders whose review could not be read: the list and the average then miss them.
  int _unread = 0;
  /// Only the newest load may answer: an older failure must not mark fresh data incomplete.
  int _generation = 0;
  String? _service;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order, RealtimeTopics.review};

  @override
  Future<void> liveReload() => _load();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    // The last failure stays until a load succeeds, so a retry does not flash the empty state.
    setState(() => _loading = true);
    try {
      final orders = await widget.api.list();
      final completed = orders.where((o) => o.status == OrderStatus.completed && o.specialistId == widget.specialist.id).toList();
      var unread = 0;
      final fetched = await Future.wait(completed.map((order) async {
        try {
          final review = (await widget.api.feedback(order.id)).review;
          return review == null ? null : (order: order, review: review);
        } catch (_) {
          unread++; // one unreadable order must not hide the others
          return null;
        }
      }));
      final rows = [for (final row in fetched) ?row]..sort((a, b) => b.review.createdAt.compareTo(a.review.createdAt));
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = null;
        _rows = rows;
        _unread = unread;
        _loading = false;
        final services = {for (final row in rows) row.order.serviceTitle};
        if (_service != null && !services.contains(_service)) _service = null;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _open(Order order) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderScreen(order: order, api: widget.api)));
    if (mounted) await _load();
  }

  String get _initials => specialistInitials(widget.specialist.name);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: BizAppBar(
        title: Text(s['employeeReviewsTitle']),
        actions: [
          IconButton(
            key: const Key('employee-reviews-refresh'),
            tooltip: s['refresh'],
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _body(s),
    );
  }

  Widget _body(Strings s) {
    if (_loading && _rows == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          _identityCard(s, const []),
          const SizedBox(height: ZSpace.md),
          for (var i = 0; i < 3; i++)
            const Padding(padding: EdgeInsets.only(bottom: ZSpace.md), child: ZSkeleton(height: 96)),
        ],
      );
    }
    final error = _error;
    if (error != null && _rows == null) {
      if (isOfflineError(error)) {
        return ZOfflineState(
          key: const Key('employee-reviews-offline'),
          title: s['offlineTitle'],
          message: s['offlineBody'],
          retryLabel: s['retry'],
          onRetry: _load,
        );
      }
      return ZErrorState(
        key: const Key('employee-reviews-error'),
        title: s['reviewsFailed'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    final all = _rows ?? const <_ReviewRow>[];
    final shown = [for (final row in all) if (_service == null || row.order.serviceTitle == _service) row];
    // A failed refresh or an unreadable order leaves the list incomplete: say so.
    final incomplete = _error != null || _unread > 0;
    if (all.isEmpty && incomplete) {
      if (_error != null && isOfflineError(_error!)) {
        return ZOfflineState(key: const Key('employee-reviews-offline'), title: s['offlineTitle'], message: s['offlineBody'], retryLabel: s['retry'], onRetry: _load);
      }
      return ZErrorState(
        key: const Key('employee-reviews-error'),
        title: s['reviewsFailed'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          _identityCard(s, shown),
          const SizedBox(height: ZSpace.md),
          if (incomplete) ...[
            ReviewsIncompleteNotice(onRetry: _load),
            const SizedBox(height: ZSpace.md),
          ],
          if (shown.isEmpty)
            ZEmptyState(
              key: const Key('employee-reviews-empty'),
              title: s['reviewsEmptyTitle'],
              message: s['reviewsEmptyBody'],
              actionLabel: s['refresh'],
              onAction: _load,
            )
          else ...[
            _breakdownCard(s, shown),
            const SizedBox(height: ZSpace.md),
            _filterRow(s, all),
            const SizedBox(height: ZSpace.md),
            for (final row in shown) ...[
              _reviewCard(s, row),
              const SizedBox(height: ZSpace.md),
            ],
          ],
        ],
      ),
    );
  }

  double _average(List<_ReviewRow> rows) {
    if (rows.isEmpty) return 0;
    final total = rows.fold<int>(0, (sum, row) => sum + row.review.rating);
    return (total / rows.length * 10).round() / 10;
  }

  /// Review dates in the mock carry no time («18 дек 2026»).
  String _dateLabel(Strings s, DateTime d) {
    final months = switch (s.lang) { 'kk' => monthsKk, 'en' => monthsEn, _ => monthsRu };
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  /// `BizColors.brand` violet used across the Business reference headers/cards.
  static const _violet = BizColors.brand;

  Widget _identityCard(Strings s, List<_ReviewRow> shown) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return _RefCard(
      child: Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
            child: Text(_initials, style: theme.textTheme.titleLarge?.copyWith(color: _violet, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: ZSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.specialist.name,
                  key: const Key('employee-reviews-name'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
                if (widget.specialist.specialtyFor(s.lang) != null)
                  Text(
                    widget.specialist.specialtyFor(s.lang)!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
                  ),
                const SizedBox(height: ZSpace.xs),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: widget.specialist.active && widget.specialist.available ? BizColors.successSurface : colors.skeleton, borderRadius: BorderRadius.circular(999)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: widget.specialist.active && widget.specialist.available ? BizColors.successStrong : colors.muted)),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        !widget.specialist.active ? s['inactive'] : widget.specialist.available ? s['employeeActive'] : s['offShift'],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(color: widget.specialist.active && widget.specialist.available ? BizColors.success : colors.muted, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ]),
                ),
              ],
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: ZSpace.xs),
                decoration: BoxDecoration(
                  border: Border.all(color: _violet.withValues(alpha: 0.35)),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.star, size: 20, color: _violet),
                    const SizedBox(width: ZSpace.xs),
                    Flexible(
                      child: Text(
                        shown.isEmpty ? '—' : ratingText(s.lang, _average(shown)),
                        key: const Key('employee-reviews-rating'),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: ZSpace.xs),
              Text(
                reviewCountText(s.lang, shown.length),
                key: const Key('employee-reviews-count'),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _breakdownCard(Strings s, List<_ReviewRow> shown) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final average = _average(shown);
    final filled = average.round().clamp(0, 5);
    return _RefCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                ratingText(s.lang, average),
                key: const Key('employee-reviews-average'),
                style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: ZSpace.xs),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var star = 1; star <= 5; star++)
                    Icon(star <= filled ? Icons.star : Icons.star_border, size: 18, color: star <= filled ? _violet : colors.muted),
                ],
              ),
            ],
          ),
          const SizedBox(width: ZSpace.md),
          Expanded(
            child: Column(
              children: [
                for (var star = 5; star >= 1; star--)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Text('$star', style: theme.textTheme.bodySmall),
                        const SizedBox(width: 2),
                        const Icon(Icons.star, size: 14, color: _violet),
                        const SizedBox(width: ZSpace.sm),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: shown.isEmpty ? 0 : shown.where((row) => row.review.rating == star).length / shown.length,
                              minHeight: 8,
                              backgroundColor: colors.skeleton,
                              valueColor: const AlwaysStoppedAnimation(_violet),
                            ),
                          ),
                        ),
                        const SizedBox(width: ZSpace.sm),
                        SizedBox(
                          width: 44,
                          child: Text(
                            '${shown.isEmpty ? 0 : (shown.where((row) => row.review.rating == star).length * 100 / shown.length).round()}%',
                            key: Key('employee-reviews-pct-$star'),
                            textAlign: TextAlign.right,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterRow(Strings s, List<_ReviewRow> all) {
    final theme = Theme.of(context);
    final services = ({for (final row in all) row.order.serviceTitle}).toList()..sort();
    final selectedLabel = _service ?? s['employeeReviewsByService'];
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
          decoration: BoxDecoration(color: _violet, borderRadius: BorderRadius.circular(999)),
          child: Text(
            '${s['employeeReviewsAll']} (${all.length})',
            key: const Key('employee-reviews-chip-all'),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: ZSpace.sm),
        Flexible(
          child: PopupMenuButton<String?>(
            key: const Key('employee-reviews-service-filter'),
            tooltip: s['employeeReviewsByService'],
            initialValue: _service,
            onSelected: (value) => setState(() => _service = value),
            itemBuilder: (context) => [
              PopupMenuItem<String?>(value: null, child: Text(s['employeeReviewsAllServices'])),
              for (final service in services) PopupMenuItem<String?>(value: service, child: Text(service)),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      selectedLabel,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(color: _violet, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: ZSpace.xs),
                  const Icon(Icons.keyboard_arrow_down, size: 18, color: _violet),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _reviewCard(Strings s, _ReviewRow row) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final review = row.review;
    return ZCard(
      key: Key('employee-review-${row.order.id}'),
      onTap: () => _open(row.order),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
                child: const Icon(Icons.person_outline, size: 20, color: _violet),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.order.serviceTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      _dateLabel(s, review.createdAt),
                      style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          Row(
            children: [
              for (var star = 1; star <= 5; star++)
                Icon(star <= review.rating ? Icons.star : Icons.star_border, size: 18, color: star <= review.rating ? _violet : colors.muted),
            ],
          ),
          if (review.comment.isNotEmpty) ...[
            const SizedBox(height: ZSpace.xs),
            Text(review.comment),
          ],
        ],
      ),
    );
  }
}

/// White reference card (20dp radius) over the page background; theme-aware surface.
class _RefCard extends StatelessWidget {
  const _RefCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Material(
      color: z.card,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(20),
      child: Padding(padding: const EdgeInsets.all(ZSpace.md), child: child),
    );
  }
}
