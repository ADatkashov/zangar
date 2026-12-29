import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/control_palette.dart';
import '../ui/section_layout.dart';
import '../ui/strings.dart';
import 'beauty_kit.dart';

/// Review publication (`GET /control/reviews`, `PUT .../publication`). The API has no rejection with a reason.
class BeautyReviewsScreen extends StatefulWidget {
  const BeautyReviewsScreen({super.key, required this.api, required this.canPublish});
  final BeautyControlApi api;
  final bool canPublish;

  @override
  State<BeautyReviewsScreen> createState() => _BeautyReviewsScreenState();
}

class _BeautyReviewsScreenState extends State<BeautyReviewsScreen> {
  bool? _published = false; // the moderation queue first
  int _version = 0;

  Future<void> _publish(ControlReview r) async {
    final ok = await runBeauty(context, () => widget.api.setReviewPublished(r.id, !r.review.published));
    if (ok && mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: s['tabReviews'], subtitle: s['beautyReviewsNote']),
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
          child: Wrap(
            spacing: ZSpace.sm,
            children: [
              for (final (value, id, label) in const [
                (false, 'hidden', 'beautyHidden'),
                (true, 'published', 'beautyPublished'),
                (null, 'all', 'filterAll'),
              ])
                ChoiceChip(
                  key: Key('beauty-reviews-$id'),
                  label: Text(s[label]),
                  selected: _published == value,
                  onSelected: (_) => setState(() => _published = value),
                ),
            ],
          ),
        ),
        Expanded(
          child: BeautyPaged<ControlReview>(
            version: (_published, _version),
            emptyText: s['beautyReviewsEmpty'],
            fetch: (page, size) => widget.api.reviews(published: _published, page: page, size: size),
            row: (context, r, _) => Padding(
              key: Key('beauty-review-${r.id}'),
              padding: const EdgeInsets.all(ZSpace.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      for (var i = 1; i <= 5; i++)
                        Icon(i <= r.review.rating ? Icons.star : Icons.star_outline, size: 16, color: controlAmber),
                      const Spacer(),
                      BeautyPill(s[r.review.published ? 'beautyPublished' : 'beautyHidden'],
                          r.review.published ? ZStatusKind.success : ZStatusKind.pending),
                    ],
                  ),
                  const SizedBox(height: ZSpace.xs),
                  Text(r.review.comment ?? s['beautyNoComment']),
                  const SizedBox(height: ZSpace.xs),
                  Text(
                    [
                      r.salonName,
                      r.review.serviceTitle,
                      ?r.review.specialistName,
                      r.appointmentNumber,
                      visitTime(r.review.createdAt),
                    ].join(' · '),
                    style: mutedStyle(context),
                  ),
                  if (widget.canPublish)
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton(
                        key: Key('beauty-publish-${r.id}'),
                        onPressed: () => _publish(r),
                        child: Text(s[r.review.published ? 'beautyHide' : 'beautyPublish']),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
