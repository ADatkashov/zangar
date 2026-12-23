import 'package:material_ui/material_ui.dart';

import '../reviews/review_insights_api.dart';
import 'localization/wire_strings.dart';

typedef ComplaintChoice = ({String decision, String? resolution, bool hideReview});

/// Decision on a complaint. Resolve and reject need a resolution text; hiding the review is possible only when resolving.
/// Returns null when cancelled.
Future<ComplaintChoice?> showComplaintDecision(BuildContext context, ReviewComplaint c) {
  final w = WireStrings.of(context);
  final text = TextEditingController();
  var decision = c.status == 'new' ? 'in_work' : 'resolved';
  var hide = false;
  return showDialog<ComplaintChoice>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final needsText = decision != 'in_work';
        final ok = !needsText || text.text.trim().isNotEmpty;
        return AlertDialog(
          title: Text('${w['rcReview']} ${c.number}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RadioGroup<String>(
                  groupValue: decision,
                  onChanged: (v) => set(() {
                    decision = v ?? decision;
                    if (decision != 'resolved') hide = false;
                  }),
                  child: Column(
                    children: [
                      for (final d in [if (c.status == 'new') 'in_work', 'resolved', 'rejected'])
                        RadioListTile<String>(key: Key('rc-opt-$d'), value: d, title: Text(w.wire('rcDecision', d))),
                    ],
                  ),
                ),
                if (needsText)
                  TextField(
                    key: const Key('rc-resolution'),
                    controller: text,
                    maxLength: 500,
                    minLines: 1,
                    maxLines: 4,
                    onChanged: (_) => set(() {}),
                    decoration: InputDecoration(labelText: w['rcResolution']),
                  ),
                if (decision == 'resolved')
                  CheckboxListTile(
                    key: const Key('rc-hide'),
                    contentPadding: EdgeInsets.zero,
                    value: hide,
                    onChanged: (v) => set(() => hide = v ?? false),
                    title: Text(w['rcHideReview']),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(w['cancel'])),
            FilledButton(
              key: const Key('rc-confirm'),
              onPressed: ok ? () => Navigator.of(ctx).pop((decision: decision, resolution: needsText ? text.text.trim() : null, hideReview: hide)) : null,
              child: Text(w['rcConfirm']),
            ),
          ],
        );
      },
    ),
  );
}
