import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../reviews/review_insights_api.dart';
import 'localization/moderation_v31_loc.dart';
import 'localization/wire_strings.dart';
import 'review_v31_parts.dart';

V31Tag _priority(WireStrings w, ReviewComplaint c) => V31Tag(
  label: w.wire('rcPriority', c.priority),
  tone: c.priority == 'high' ? V31Tone.warning : V31Tone.neutral,
);

V31Tag _status(WireStrings w, ReviewComplaint c) => V31Tag(
  label: w.wire('rcSt', c.status),
  tone: switch (c.status) {
    'new' => V31Tone.primary,
    'in_work' => V31Tone.warning,
    'resolved' => V31Tone.success,
    _ => V31Tone.neutral,
  },
  icon: c.status == 'new' ? Icons.info_outline : Icons.schedule,
);

/// The review under complaint: order, complaint number, the review text and what was said about it.
List<Widget> _subject(BuildContext context, ReviewComplaint c) {
  final w = WireStrings.of(context);
  final v = v31Of(context);
  final muted = ZV31Text.caption.copyWith(color: v.inkMuted);
  return [
    Text(
      ModStrings.of(context).count('complaintTitle', c.orderNumber),
      style: ZV31Text.bodyStrong.copyWith(color: v.ink),
    ),
    Wrap(
      spacing: ZSpace.xs,
      children: [
        Text(c.number, style: muted),
        Text('★ ${c.rating}', style: muted),
        if (!c.reviewPublished) Text(w['rcHidden'], style: muted),
      ],
    ),
    if ((c.reviewComment ?? '').isNotEmpty) Text('«${c.reviewComment}»', style: muted, maxLines: 3, overflow: TextOverflow.ellipsis),
    if ((c.comment ?? '').isNotEmpty) Text(c.comment!, style: muted),
    if ((c.resolution ?? '').isNotEmpty) Text('${w['rcResolution']}: ${c.resolution}', style: muted),
  ];
}

/// The wide table (frame 127:249390). A row with [onDecide] opens the decision.
class ComplaintTable extends StatelessWidget {
  const ComplaintTable({super.key, required this.items, required this.onDecide});
  final List<ReviewComplaint> items;

  /// Null for a complaint that cannot be decided.
  final VoidCallback? Function(ReviewComplaint complaint) onDecide;

  static const _flex = [30, 18, 22, 12, 12];

  @override
  Widget build(BuildContext context) {
    final w = WireStrings.of(context);
    final l = ModStrings.of(context);
    final v = v31Of(context);
    Widget cells(List<Widget> children, {CrossAxisAlignment align = CrossAxisAlignment.center}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: ZSpace.xs),
      child: Row(
        crossAxisAlignment: align,
        children: [
          for (final (i, child) in children.indexed)
            Expanded(flex: _flex[i], child: Padding(padding: const EdgeInsets.only(right: ZSpace.sm), child: child)),
        ],
      ),
    );
    final head = ZV31Text.captionStrong.copyWith(color: v.inkMuted);
    final body = ZV31Text.body.copyWith(color: v.ink);
    return V31Pane(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: v.surfaceAlt,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: cells([
                Text(l['thComplaint'], style: head),
                Text(l['thBy'], style: head),
                Text(l['thReason'], style: head),
                Text(l['thPriority'], style: head),
                Text(l['status'], style: head),
              ]),
            ),
          ),
          for (final c in items) ...[
            const Divider(height: 1),
            InkWell(
              key: onDecide(c) == null ? Key('rc-${c.id}') : Key('rc-decide-${c.id}'),
              onTap: onDecide(c),
              child: cells([
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: _subject(context, c)),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.partnerName, style: body),
                    Text(wireStamp(c.createdAt), style: ZV31Text.caption.copyWith(color: v.inkMuted)),
                  ],
                ),
                Text(w.wire('rcReason', c.reason), style: body),
                Align(alignment: Alignment.centerLeft, child: _priority(w, c)),
                Align(alignment: Alignment.centerLeft, child: _status(w, c)),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}

/// One complaint on narrow layouts.
class ComplaintCard extends StatelessWidget {
  const ComplaintCard({super.key, required this.complaint, required this.onDecide});
  final ReviewComplaint complaint;
  final VoidCallback? onDecide;

  @override
  Widget build(BuildContext context) {
    final c = complaint;
    final w = WireStrings.of(context);
    final v = v31Of(context);
    return V31Pane(
      key: Key('rc-${c.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ..._subject(context, c),
          const SizedBox(height: ZSpace.xs),
          Text(
            '${w['rcBy']}: ${c.partnerName} · ${w.wire('rcReason', c.reason)} · ${wireStamp(c.createdAt)}',
            style: ZV31Text.caption.copyWith(color: v.inkMuted),
          ),
          const SizedBox(height: ZSpace.xs),
          Wrap(spacing: ZSpace.xs, runSpacing: ZSpace.xs, children: [_priority(w, c), _status(w, c)]),
          if (onDecide != null) ...[
            const SizedBox(height: ZSpace.sm),
            FilledButton(key: Key('rc-decide-${c.id}'), style: v31Button(context), onPressed: onDecide, child: Text(w['rcReview'])),
          ],
        ],
      ),
    );
  }
}
