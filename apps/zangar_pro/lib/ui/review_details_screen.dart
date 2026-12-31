import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'review_card.dart';
import 'strings.dart';

/// One review (Figma V3.1 `127:203931`): score, text, state, the criteria the client answered and the order. The Pro
/// contract has no client identity, photos or replies.
class ReviewDetailsScreen extends StatelessWidget {
  const ReviewDetailsScreen({super.key, required this.review, required this.onOpenJob});

  final ProReview review;
  final void Function(String bookingId) onOpenJob;

  Widget _criterion(BuildContext context, String label, bool value) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Semantics(
      label: '$label: ${s[value ? 'a11yYes' : 'a11yNo']}',
      excludeSemantics: true,
      child: ZV31ListRow(
        leading: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusThumb)),
          child: Icon(value ? Icons.check : Icons.close, size: 20, color: z.ink),
        ),
        title: label,
        // Said in words too: the frame only draws the positive answer.
        subtitle: value ? null : s['a11yNo'],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final r = review;
    final comment = r.comment?.trim() ?? '';
    final order = r.orderNumber == null ? null : s['orderNumberTitle'].replaceAll('{n}', r.orderNumber!);
    return Scaffold(
      body: Column(
        children: [
          ZV31AppBar.back(
            title: s['reviewDetails'],
            backLabel: MaterialLocalizations.of(context).backButtonTooltip,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: ReviewScore(rating: r.rating, style: ZV31Text.display, starSize: 40),
                ),
                if (comment.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text('«$comment»', style: ZV31Text.subtitle.copyWith(color: z.ink)),
                ],
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ZV31StatusTag(
                    s[r.published ? 'reviewPublished' : 'notPublished'],
                    tone: r.published ? ZV31Tone.success : ZV31Tone.warning,
                  ),
                ),
                const SizedBox(height: 4),
                if (r.punctual != null) _criterion(context, s['critPunctual'], r.punctual!),
                if (r.quality != null) _criterion(context, s['critQuality'], r.quality!),
                if (r.tidy != null) _criterion(context, s['critTidy'], r.tidy!),
                ZV31ListRow(
                  key: const Key('review-order-card'),
                  icon: ZV31Glyph.list,
                  title: r.serviceTitle,
                  subtitle: [?order, s['toJob']].join(' · '),
                  onTap: () => onOpenJob(r.bookingId),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
