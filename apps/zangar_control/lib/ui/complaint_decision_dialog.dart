import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../reviews/review_insights_api.dart';
import 'localization/moderation_v31_loc.dart';
import 'localization/wire_strings.dart';
import 'review_v31_parts.dart';

typedef ComplaintChoice = ({String decision, String? resolution, bool hideReview});

/// Decision on a complaint (frame 127:249426). Resolve and reject need a resolution text; hiding the review is possible
/// only when resolving. Returns null when cancelled.
Future<ComplaintChoice?> showComplaintDecision(BuildContext context, ReviewComplaint c) {
  final w = WireStrings.of(context);
  final l = ModStrings.of(context);
  final v = v31Of(context);
  final text = TextEditingController();
  var decision = c.status == 'new' ? 'in_work' : 'resolved';
  var hide = false;
  const labels = {'in_work': 'takeWork', 'resolved': 'uphold', 'rejected': 'dismiss'};
  return showDialog<ComplaintChoice>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final needsText = decision != 'in_work';
        final ok = !needsText || text.text.trim().isNotEmpty;
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(v.radiusCard)),
          title: Text(l.count('complaintTitle', c.orderNumber), style: ZV31Text.title.copyWith(color: v.ink)),
          content: SizedBox(
            width: 472,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RadioGroup<String>(
                    groupValue: decision,
                    onChanged: (value) => set(() {
                      decision = value ?? decision;
                      if (decision != 'resolved') hide = false;
                    }),
                    child: Column(
                      children: [
                        for (final d in [if (c.status == 'new') 'in_work', 'resolved', 'rejected'])
                          RadioListTile<String>(
                            key: Key('rc-opt-$d'),
                            value: d,
                            contentPadding: EdgeInsets.zero,
                            minTileHeight: 60,
                            title: Text(l[labels[d]!], style: ZV31Text.body.copyWith(color: v.ink)),
                          ),
                      ],
                    ),
                  ),
                  if (needsText) ...[
                    const SizedBox(height: ZSpace.sm),
                    Text(l['resolution'], style: ZV31Text.captionStrong.copyWith(color: v.inkMuted)),
                    const SizedBox(height: 6),
                    TextField(
                      key: const Key('rc-resolution'),
                      controller: text,
                      maxLength: 500,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(counterText: ''),
                      onChanged: (_) => set(() {}),
                    ),
                  ],
                  if (decision == 'resolved')
                    CheckboxListTile(
                      key: const Key('rc-hide'),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: hide,
                      onChanged: (value) => set(() => hide = value ?? false),
                      title: Text(w['rcHideReview'], style: ZV31Text.body.copyWith(color: v.ink)),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(style: v31Button(context), onPressed: () => Navigator.of(ctx).pop(), child: Text(w['cancel'])),
            FilledButton(
              key: const Key('rc-confirm'),
              style: v31Button(context, width: 180),
              onPressed: ok ? () => Navigator.of(ctx).pop((decision: decision, resolution: needsText ? text.text.trim() : null, hideReview: hide)) : null,
              child: Text(w['rcConfirm']),
            ),
          ],
        );
      },
    ),
  );
}
