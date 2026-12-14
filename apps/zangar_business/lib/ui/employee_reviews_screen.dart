import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'order_screen.dart';
import 'strings.dart';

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

class _EmployeeReviewsScreenState extends State<EmployeeReviewsScreen> {
  List<_ReviewRow>? _rows;
  Object? _error;
  bool _loading = true;
  String? _service;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final orders = await widget.api.list();
      final completed = orders.where((o) => o.status == OrderStatus.completed && o.specialistId == widget.specialist.id).toList();
      final fetched = await Future.wait(completed.map((order) async {
        try {
          final review = (await widget.api.feedback(order.id)).review;
          return review == null ? null : (order: order, review: review);
        } catch (_) {
          return null; // one unreadable order must not hide the others
        }
      }));
      final rows = [for (final row in fetched) ?row]..sort((a, b) => b.review.createdAt.compareTo(a.review.createdAt));
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _loading = false;
        final services = {for (final row in rows) row.order.serviceTitle};
        if (_service != null && !services.contains(_service)) _service = null;
      });
    } catch (e) {
      if (!mounted) return;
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

  String get _initials {
    final parts = widget.specialist.name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => String.fromCharCode(p.runes.first).toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      body: Column(
        children: [
          _header(s),
          Expanded(child: _body(s)),
        ],
      ),
    );
  }

  /// Violet reference header (ref 55): wordmark row with back/refresh, centered title.
  Widget _header(Strings s) {
    final t = Theme.of(context).textTheme;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF5B21B6), Color(0xFF7025EF), Color(0xFF8B5CF6)],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.sm, ZSpace.xs, ZSpace.sm, ZSpace.md),
          child: Column(
            children: [
              Row(
                children: [
                  BackButton(color: Colors.white, onPressed: () => Navigator.of(context).maybePop()),
                  const ZangarSparkleMark(size: 26, colors: [Colors.white, Color(0xFFE9E4FF), Color(0xFFCDBFFF)]),
                  const SizedBox(width: ZSpace.sm),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'ZANGAR',
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: t.titleSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.28), borderRadius: BorderRadius.circular(6)),
                          child: const Text(
                            'BUSINESS',
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    key: const Key('employee-reviews-refresh'),
                    tooltip: s['refresh'],
                    onPressed: _loading ? null : _load,
                    icon: const Icon(Icons.refresh, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.sm),
              Text(
                s['employeeReviewsTitle'],
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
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
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          _identityCard(s, shown),
          const SizedBox(height: ZSpace.md),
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

  String _formatAverage(Strings s, double value) => value.toStringAsFixed(1).replaceAll('.', s.lang == 'en' ? '.' : ',');

  /// `const Color(0xFF7025EF)` violet used across the Business reference headers/cards.
  static const _violet = Color(0xFF7025EF);

  Widget _identityCard(Strings s, List<_ReviewRow> shown) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return _RefCard(
      child: Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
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
                if (widget.specialist.active)
                  ZStatusBadge(kind: ZStatusKind.confirmed, label: s['employeeActive'])
                else
                  ZStatusBadge(kind: ZStatusKind.declined, label: s['inactive']),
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
                        shown.isEmpty ? '—' : _formatAverage(s, _average(shown)),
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
                '${shown.length} ${s['employeeReviewsCountLabel']}',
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
                _formatAverage(s, average),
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
                          width: 36,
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
                color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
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
                backgroundColor: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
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
                      formatWhen(s.lang, review.createdAt),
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
