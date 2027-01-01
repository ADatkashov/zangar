import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_states.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../realtime/live_reload.dart';
import 'order_screen.dart';
import 'reviews_incomplete_notice.dart';
import 'specialist_presentation.dart';
import 'strings.dart';
import 'team_v31.dart';

typedef _ReviewRow = ({Order order, OrderReview review});

/// Ratings and reviews of one specialist (BZ-V3-079): the average over the reviews the partner
/// contract actually returns for that specialist's completed orders, a service filter, the reviews
/// and the star distribution of exactly those rows. Nothing is invented.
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

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return TeamPage(
      title: s['employeeReviewsTitle'],
      trailing: IconButton(
        key: const Key('employee-reviews-refresh'),
        tooltip: s['refresh'],
        onPressed: _loading ? null : _load,
        icon: const Icon(Icons.refresh),
      ),
      builder: _body,
    );
  }

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    if (_loading && _rows == null) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _header(s, const []),
          const SizedBox(height: 16),
          for (var i = 0; i < 3; i++) const Padding(padding: EdgeInsets.only(bottom: 12), child: ZSkeleton(height: 56)),
        ],
      );
    }
    final error = _error;
    if (error != null && _rows == null) return ReviewsFailure(error: error, keyPrefix: 'employee-reviews', onRetry: _load);
    final all = _rows ?? const <_ReviewRow>[];
    final shown = [for (final row in all) if (_service == null || row.order.serviceTitle == _service) row];
    // A failed refresh or an unreadable order leaves the list incomplete: say so.
    final incomplete = _error != null || _unread > 0;
    if (all.isEmpty && incomplete) return ReviewsFailure(error: _error, keyPrefix: 'employee-reviews', onRetry: _load);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        children: [
          _header(s, shown),
          const SizedBox(height: 16),
          if (incomplete) ...[ReviewsIncompleteNotice(onRetry: _load), const SizedBox(height: 12)],
          if (shown.isEmpty)
            BizEmptyState(
              key: const Key('employee-reviews-empty'),
              title: s['reviewsEmptyTitle'],
              message: s['reviewsEmptyBody'],
              actionLabel: s['refresh'],
              onAction: _load,
            )
          else ...[
            _filterRow(s, all),
            const SizedBox(height: 4),
            for (final row in shown) ...[_reviewRow(s, z, row), const Divider(height: 1)],
            const SizedBox(height: 20),
            _breakdown(s, z, shown),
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

  Widget _header(Strings s, List<_ReviewRow> shown) {
    final average = Text(
      shown.isEmpty ? '—' : ratingText(s.lang, _average(shown)),
      key: const Key('employee-reviews-rating'),
    );
    return TeamPersonHeader(
      name: widget.specialist.name,
      nameKey: const Key('employee-reviews-name'),
      lines: [
        TeamFacts([
          Wrap(spacing: 4, children: [Text(s['employeeReviewsAverage']), average]),
          Text(reviewCountText(s.lang, shown.length), key: const Key('employee-reviews-count')),
        ]),
      ],
    );
  }

  Widget _filterRow(Strings s, List<_ReviewRow> all) {
    final services = ({for (final row in all) row.order.serviceTitle}).toList()..sort();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        TeamChip(
          key: const Key('employee-reviews-chip-all'),
          label: '${s['employeeReviewsAll']} (${all.length})',
          selected: _service == null,
          onTap: () => setState(() => _service = null),
        ),
        // The menu cannot report a picked null, so «all services» is the empty string.
        PopupMenuButton<String>(
          key: const Key('employee-reviews-service-filter'),
          tooltip: s['employeeReviewsByService'],
          onSelected: (value) => setState(() => _service = value.isEmpty ? null : value),
          itemBuilder: (context) => [
            PopupMenuItem<String>(value: '', child: Text(s['employeeReviewsAllServices'])),
            for (final service in services) PopupMenuItem<String>(value: service, child: Text(service)),
          ],
          child: IgnorePointer(
            child: TeamChip(label: _service ?? s['employeeReviewsByService'], selected: _service != null, onTap: () {}),
          ),
        ),
      ],
    );
  }

  /// The partner review carries no customer identity, so a row names the score, the service and the date.
  Widget _reviewRow(Strings s, ZV31 z, _ReviewRow row) {
    final review = row.review;
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return InkWell(
      key: Key('employee-review-${row.order.id}'),
      onTap: () => _open(row.order),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              s['employeeReviewScore'].replaceAll('{n}', '${review.rating}').replaceAll('{service}', row.order.serviceTitle),
              style: ZV31Text.subtitle.copyWith(color: z.ink),
            ),
            if (review.comment.isNotEmpty) Text(review.comment, style: muted),
            Text(_dateLabel(s, review.createdAt), style: ZV31Text.micro.copyWith(color: z.inkMuted)),
          ],
        ),
      ),
    );
  }

  /// Star distribution of exactly the rows shown above.
  Widget _breakdown(Strings s, ZV31 z, List<_ReviewRow> shown) {
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    int percent(int star) => shown.isEmpty ? 0 : (shown.where((row) => row.review.rating == star).length * 100 / shown.length).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(s['employeeReviewsBreakdown'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
            Text(ratingText(s.lang, _average(shown)), key: const Key('employee-reviews-average'), style: muted),
          ],
        ),
        for (var star = 5; star >= 1; star--)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                Text('$star', style: muted),
                const SizedBox(width: 2),
                Icon(Icons.star, size: 14, color: z.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(z.radiusFull),
                    child: LinearProgressIndicator(
                      value: percent(star) / 100,
                      minHeight: 8,
                      backgroundColor: z.surfaceAlt,
                      valueColor: AlwaysStoppedAnimation(z.primary),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 44),
                  child: Text('${percent(star)}%', key: Key('employee-reviews-pct-$star'), textAlign: TextAlign.right, style: muted),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
