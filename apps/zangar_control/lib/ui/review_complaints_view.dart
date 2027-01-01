import '../admin/access_scope.dart';
import '../admin/access.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../reviews/review_insights_api.dart';
import 'complaint_decision_dialog.dart';
import 'localization/moderation_v31_loc.dart';
import 'localization/wire_strings.dart';
import 'paged_view.dart';
import 'review_complaint_rows.dart';
import 'review_range_button.dart';
import 'review_v31_parts.dart';
import 'wire_errors.dart';
import '../realtime/live.dart';

const complaintReasons = ['inaccurate', 'abusive', 'not_real', 'not_order', 'extortion', 'other'];

/// Complaints that businesses filed about reviews (frame 127:249390): status tabs with the server counters, reason / priority / period
/// filters, search and the decision (take into work, resolve with optional hiding of the review, reject). The author column of the
/// reference is the complaining company: consumer identity is never exposed.
class ReviewComplaintsView extends StatefulWidget {
  const ReviewComplaintsView({super.key, required this.api, this.tabs = const []});
  final ReviewInsightsApi api;

  /// The section tabs, drawn on the left of the filter row.
  final List<Widget> tabs;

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

  VoidCallback? _decision(ReviewComplaint c) {
    final open = c.status == 'new' || c.status == 'in_work';
    if (!open || !AccessScope.can(context, Perm.disputesResolve)) return null;
    return () => _decide(c);
  }

  Widget _statusChips(WireStrings w) {
    final c = _counts;
    final all = c == null ? null : c.created + c.inWork + c.resolved + c.rejected;
    String label(String key, int? n) => n == null ? w[key] : '${w[key]} ($n)';
    return V31ChipRow(
      children: [
        for (final (id, key, n) in [
          (null, 'rcAll', all),
          ('new', 'rcNew', c?.created),
          ('in_work', 'rcInWork', c?.inWork),
          ('resolved', 'rcResolved', c?.resolved),
          ('rejected', 'rcRejected', c?.rejected),
        ])
          V31Chip(label: label(key, n), active: _status == id, onTap: () => _refresh(() => _status = id)),
      ],
    );
  }

  Widget _filterRow(WireStrings w) {
    final l = ModStrings.of(context);
    final filters = Wrap(
      spacing: ZSpace.xs,
      runSpacing: ZSpace.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 300,
          child: TextField(
            key: const Key('rc-search'),
            maxLength: 120,
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 350), () => _refresh(() => _query = v.trim()));
            },
            decoration: InputDecoration(
              hintText: w['rcSearch'],
              prefixIcon: const Icon(Icons.search, size: 20),
              filled: true,
              fillColor: v31Of(context).surfaceAlt,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(v31Of(context).radiusControl),
                borderSide: BorderSide.none,
              ),
              counterText: '',
            ),
          ),
        ),
        V31MenuChip(
          key: const Key('rc-priority'),
          label: l['thPriority'],
          allLabel: w['rcAllPriorities'],
          values: {for (final r in ['high', 'medium', 'low']) r: w.wire('rcPriority', r)},
          value: _priority,
          onChanged: (v) => _refresh(() => _priority = v),
        ),
        V31MenuChip(
          key: const Key('rc-reason'),
          label: l['thReason'],
          allLabel: w['rcAllReasons'],
          values: {for (final r in complaintReasons) r: w.wire('rcReason', r)},
          value: _reason,
          onChanged: (v) => _refresh(() => _reason = v),
        ),
        ReviewRangeButton(range: _range, chipLabel: l['period'], onChanged: (r) => _refresh(() => _range = r)),
      ],
    );
    final side = MediaQuery.sizeOf(context).width < 600 ? ZSpace.md : ZSpace.lg;
    return Padding(
      padding: EdgeInsets.fromLTRB(side, ZSpace.md, side, 0),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: ZSpace.md,
        runSpacing: ZSpace.xs,
        children: [
          if (widget.tabs.isNotEmpty) Wrap(spacing: ZSpace.xs, children: widget.tabs),
          filters,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = WireStrings.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 900 && MediaQuery.textScalerOf(context).scale(14) <= 18;
        final head = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_filterRow(w), _statusChips(w)]);
        return Column(
          key: const Key('rc-body'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Bounded so the filters of a short phone screen scroll instead of squeezing the list out.
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: box.maxHeight * 0.55),
              child: SingleChildScrollView(child: head),
            ),
            Expanded(
              child: PagedView<ReviewComplaint>(
                topics: LiveTopics.reviews,
                version: _version,
                fetch: _fetch,
                emptyText: w['rcEmpty'],
                bodyBuilder: wide ? (context, items) => ComplaintTable(items: items, onDecide: _decision) : null,
                itemBuilder: (context, c) => ComplaintCard(complaint: c, onDecide: _decision(c)),
              ),
            ),
          ],
        );
      },
    );
  }
}
