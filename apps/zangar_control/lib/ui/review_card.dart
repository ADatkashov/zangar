import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../reviews/reviews_api.dart';
import 'localization/wire_strings.dart';
import 'strings.dart';
import 'v2_list.dart';
import 'review_v31_parts.dart';

/// One review of the moderation queue on narrow layouts.
class ReviewCard extends StatelessWidget {
  const ReviewCard({super.key, required this.review, required this.busy, required this.onOpen, required this.onToggle});
  final ControlReview review;
  final bool busy;
  final void Function(ControlReview review) onOpen;
  final void Function(ControlReview review, bool published)? onToggle;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final r = review;
    final t = Theme.of(context).textTheme;
    final criteria = [
      if (r.punctual) s['reviewCriteriaPunctual'],
      if (r.quality) s['reviewCriteriaQuality'],
      if (r.tidy) s['reviewCriteriaTidy'],
    ];
    return ZCard(
      key: Key('review-${r.id}'),
      onTap: busy ? null : () => onOpen(r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // The list contract carries no client identity, so a tile stands where the reference has initials.
              const IconTile(icon: Icons.person_outline),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.serviceTitle,
                      style: t.titleSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${r.partnerName} · ${r.orderNumber}',
                      style: t.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: ZSpace.sm),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.star, size: 18, color: v31Of(context).warningFg),
                  const SizedBox(width: 4),
                  Text('${r.rating}', style: t.titleSmall),
                ],
              ),
            ],
          ),
          if ((r.comment ?? '').isNotEmpty) ...[
            const SizedBox(height: ZSpace.sm),
            Text(r.comment!, style: t.bodyMedium),
          ],
          if (criteria.isNotEmpty) ...[
            const SizedBox(height: ZSpace.sm),
            Wrap(
              spacing: ZSpace.xs,
              runSpacing: ZSpace.xs,
              children: [
                for (final c in criteria)
                  Chip(
                    avatar: const Icon(Icons.check, size: 14),
                    label: Text(c),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
          const SizedBox(height: ZSpace.md),
          ZStatusBadge(
            kind: r.published ? ZStatusKind.success : ZStatusKind.pending,
            label: r.published
                ? s['reviewsPublishedFilter']
                : s['reviewsPending'],
          ),
          const SizedBox(height: ZSpace.sm),
          if (onToggle != null)
          Align(
            alignment: Alignment.centerRight,
            child: r.published
                ? OutlinedButton(
                    key: Key('review-unpublish-${r.id}'),
                    onPressed: busy ? null : () => onToggle!(r, false),
                    child: Text(s['reviewUnpublish']),
                  )
                : FilledButton(
                    key: Key('review-publish-${r.id}'),
                    onPressed: busy ? null : () => onToggle!(r, true),
                    child: Text(s['reviewPublish']),
                  ),
          ),
          if (r.createdAt.isNotEmpty) ...[
            const SizedBox(height: ZSpace.xs),
            Text(wireIsoStamp(r.createdAt), style: t.bodySmall),
          ],
        ],
      ),
    );
  }
}
