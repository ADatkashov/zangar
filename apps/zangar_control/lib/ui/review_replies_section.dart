import '../admin/access_scope.dart';
import '../admin/access.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../reviews/review_insights_api.dart';
import 'admins/admin_parts.dart' show inlineButton;
import 'localization/wire_strings.dart';
import 'wire_errors.dart';

/// Reply thread under a review (Control and Business messages, oldest first) with a Control reply field. The consumer's
/// identity is never part of the thread.
class ReviewRepliesSection extends StatefulWidget {
  const ReviewRepliesSection({super.key, required this.api, required this.reviewId});
  final ReviewInsightsApi api;
  final String reviewId;

  @override
  State<ReviewRepliesSection> createState() => _ReviewRepliesSectionState();
}

class _ReviewRepliesSectionState extends State<ReviewRepliesSection> {
  late Future<List<ReviewReply>> _load = widget.api.replies(widget.reviewId);
  final _text = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await widget.api.reply(widget.reviewId, body);
      _text.clear();
      if (mounted) setState(() { _load = widget.api.replies(widget.reviewId); });
    } on Object catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(wireErrorText(context, e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = WireStrings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: ZSpace.md),
      child: ZCard(
        key: const Key('rv-replies'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(w['rvReplies'], style: t.titleMedium),
            const SizedBox(height: ZSpace.xs),
            FutureBuilder<List<ReviewReply>>(
              future: _load,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) return const ZSkeleton(height: 40);
                if (snap.hasError) {
                  return Row(
                    children: [
                      Expanded(child: Text(wireErrorText(context, snap.error!), key: const Key('rv-replies-error'))),
                      TextButton(onPressed: () => setState(() { _load = widget.api.replies(widget.reviewId); }), child: Text(w['retry'])),
                    ],
                  );
                }
                final items = snap.requireData;
                if (items.isEmpty) return Text(w['rvRepliesEmpty'], key: const Key('rv-replies-empty'), style: t.bodySmall?.copyWith(color: z.muted));
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final r in items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: ZSpace.xs),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${w.wire('rvRole', r.authorRole)} · ${wireStamp(r.createdAt)}', style: t.bodySmall?.copyWith(color: z.muted)),
                            Text(r.body),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
            if (AccessScope.can(context, Perm.disputesResolve)) ...[
            const SizedBox(height: ZSpace.xs),
            TextField(
              key: const Key('rv-reply-field'),
              controller: _text,
              maxLength: 1000,
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(labelText: w['rvReplyHint']),
            ),
            Wrap(
              children: [
                FilledButton(key: const Key('rv-reply-send'), style: inlineButton, onPressed: _busy ? null : _send, child: Text(w['rvReplySend'])),
              ],
            ),
            ],
          ],
        ),
      ),
    );
  }
}
