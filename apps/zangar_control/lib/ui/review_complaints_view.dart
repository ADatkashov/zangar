import '../admin/access_scope.dart';
import '../admin/access.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../reviews/review_insights_api.dart';
import 'admins/admin_parts.dart';
import 'complaint_decision_dialog.dart';
import 'localization/wire_strings.dart';
import 'paged_view.dart';
import 'review_range_button.dart';
import 'wire_errors.dart';
import 'control_palette.dart';
import '../realtime/live.dart';

const complaintReasons = ['inaccurate', 'abusive', 'not_real', 'not_order', 'extortion', 'other'];

/// Complaints that businesses filed about reviews (slot 079): status tabs with the server counters, reason / priority / period
/// filters, search and the decision (take into work, resolve with optional hiding of the review, reject). The author column of the
/// reference is the complaining company: consumer identity is never exposed.
class ReviewComplaintsView extends StatefulWidget {
  const ReviewComplaintsView({super.key, required this.api});
  final ReviewInsightsApi api;

  @override
  State<ReviewComplaintsView> createState() => _ReviewComplaintsViewState();
}

class _ReviewComplaintsViewState extends State<ReviewComplaintsView> {
  String? _status;
  String? _reason;
  String? _priority;
  DateTimeRange? _range;
  String _query = '';
  int _version = 0;
  ComplaintCounts? _counts;
  bool _busy = false;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _refresh(VoidCallback change) => setState(() {
    change();
    _version++;
  });

  Future<({int total, List<ReviewComplaint> items})> _fetch(int offset, int limit) async {
    final page = await widget.api.complaints(
      status: _status,
      reason: _reason,
      priority: _priority,
      query: _query,
      from: reviewRangeFrom(_range),
      to: reviewRangeTo(_range),
      limit: limit,
      offset: offset,
    );
    if (mounted) setState(() => _counts = page.counts);
    return (total: page.total, items: page.items);
  }

  Future<void> _decide(ReviewComplaint c) async {
    if (_busy) return;
    final choice = await showComplaintDecision(context, c);
    if (choice == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.api.decide(c.id, choice.decision, resolution: choice.resolution, hideReview: choice.hideReview);
      if (mounted) setState(() => _version++);
    } on Object catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(wireErrorText(context, e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  ZStatusKind _kind(String s) => switch (s) {
    'new' => ZStatusKind.pending,
    'in_work' => ZStatusKind.confirmed,
    'resolved' => ZStatusKind.success,
    _ => ZStatusKind.declined,
  };

  Widget _tabs(WireStrings w) {
    final c = _counts;
    final all = c == null ? null : c.created + c.inWork + c.resolved + c.rejected;
    String label(String key, int? n) => n == null ? w[key] : '${w[key]} ($n)';
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
      child: Row(
        children: [
          for (final (id, key, n) in [
            (null, 'rcAll', all),
            ('new', 'rcNew', c?.created),
            ('in_work', 'rcInWork', c?.inWork),
            ('resolved', 'rcResolved', c?.resolved),
            ('rejected', 'rcRejected', c?.rejected),
          ])
            TopTab(label: label(key, n), selected: _status == id, onTap: () => _refresh(() => _status = id)),
        ],
      ),
    );
  }

  Widget _card(ReviewComplaint c, WireStrings w) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final open = c.status == 'new' || c.status == 'in_work';
    return ZCard(
      key: Key('rc-${c.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(c.number, style: t.titleSmall?.copyWith(color: controlViolet))),
              ZStatusBadge(kind: _kind(c.status), label: w.wire('rcSt', c.status)),
            ],
          ),
          const SizedBox(height: ZSpace.xs),
          Row(
            children: [
              const Icon(Icons.star, size: 16, color: controlAmber),
              Text(' ${c.rating} · ${c.orderNumber}', style: t.bodyMedium),
              if (!c.reviewPublished) ...[const SizedBox(width: 6), Text(w['rcHidden'], style: t.bodySmall?.copyWith(color: z.muted))],
            ],
          ),
          if ((c.reviewComment ?? '').isNotEmpty) Text('«${c.reviewComment}»', style: t.bodyMedium, maxLines: 3, overflow: TextOverflow.ellipsis),
          const SizedBox(height: ZSpace.xs),
          Text(
            '${w['rcBy']}: ${c.partnerName} · ${w.wire('rcReason', c.reason)} · ${w.wire('rcPriority', c.priority)} · ${wireStamp(c.createdAt)}',
            style: t.bodySmall?.copyWith(color: z.muted),
          ),
          if ((c.comment ?? '').isNotEmpty) Text(c.comment!, style: t.bodySmall),
          if ((c.resolution ?? '').isNotEmpty) Text('${w['rcResolution']}: ${c.resolution}', style: t.bodySmall),
          if (open && AccessScope.can(context, Perm.disputesResolve)) ...[
            const SizedBox(height: ZSpace.sm),
            Wrap(
              children: [
                FilledButton(key: Key('rc-decide-${c.id}'), style: inlineButton, onPressed: _busy ? null : () => _decide(c), child: Text(w['rcReview'])),
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = WireStrings.of(context);
    return Column(
      key: const Key('rc-body'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _tabs(w),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
          child: Row(
            children: [
              FilterDrop(
                key: ValueKey('rc-reason-$_reason'),
                label: w['rcReasonLabel'],
                allLabel: w['rcAllReasons'],
                value: _reason,
                values: {for (final r in complaintReasons) r: w.wire('rcReason', r)},
                onChanged: (v) => _refresh(() => _reason = v),
              ),
              const SizedBox(width: ZSpace.xs),
              FilterDrop(
                key: ValueKey('rc-priority-$_priority'),
                label: w['rcPriorityLabel'],
                allLabel: w['rcAllPriorities'],
                value: _priority,
                values: {for (final r in ['high', 'medium', 'low']) r: w.wire('rcPriority', r)},
                onChanged: (v) => _refresh(() => _priority = v),
              ),
              ReviewRangeButton(range: _range, onChanged: (r) => _refresh(() => _range = r)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
          child: TextField(
            key: const Key('rc-search'),
            maxLength: 120,
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 350), () => _refresh(() => _query = v.trim()));
            },
            decoration: InputDecoration(hintText: w['rcSearch'], prefixIcon: const Icon(Icons.search), isDense: true, counterText: ''),
          ),
        ),
        Expanded(
          child: PagedView<ReviewComplaint>(
            topics: LiveTopics.reviews,
            version: _version,
            fetch: _fetch,
            emptyText: w['rcEmpty'],
            itemBuilder: (context, c) => _card(c, w),
          ),
        ),
      ],
    );
  }
}
