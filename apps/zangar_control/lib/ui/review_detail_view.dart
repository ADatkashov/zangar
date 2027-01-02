import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../reviews/reviews_api.dart';
import 'orders_screen.dart' show orderStatusLabel;
import 'localization/wire_strings.dart';
import 'strings.dart';
import 'control_palette.dart';

/// Header of the review card (slot 078, ref-125): back, review title with the order number, the publication badge and prev / next
/// within the loaded page. [detail] is null while loading.
class ReviewDetailHeader extends StatelessWidget {
  const ReviewDetailHeader({
    super.key,
    required this.detail,
    required this.busy,
    required this.onBack,
    required this.onPrevious,
    required this.onNext,
  });

  final ControlReviewDetail? detail;
  final bool busy;
  final VoidCallback onBack;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final r = detail?.review;
    return Row(
      children: [
        IconButton(
          key: const Key('rv-back'),
          onPressed: busy ? null : onBack,
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: const Icon(Icons.arrow_back),
        ),
        Expanded(
          child: Wrap(
            spacing: ZSpace.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                header: true,
                child: Text(
                  r == null
                      ? s['rvDetails']
                      : '${s['rvDetails']} ${r.orderNumber}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (r != null) _publicationBadge(s, r.published),
            ],
          ),
        ),
        if (onPrevious != null || onNext != null) ...[
          IconButton(
            tooltip: s['applicationPrevious'],
            onPressed: busy ? null : onPrevious,
            icon: const Icon(Icons.chevron_left),
          ),
          IconButton(
            tooltip: s['applicationNext'],
            onPressed: busy ? null : onNext,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ],
    );
  }
}

Widget _publicationBadge(Strings s, bool published) => ZStatusBadge(
  kind: published ? ZStatusKind.success : ZStatusKind.pending,
  label: s[published ? 'rvPublished' : 'reviewsPending'],
);

/// Body of the review card: review + order context on the left, moderation and history on the right (stacked on
/// narrow widths). Not in the contract and therefore not drawn: author name, replies thread, edit and delete.
class ReviewDetailBody extends StatelessWidget {
  const ReviewDetailBody({
    super.key,
    required this.detail,
    required this.busy,
    required this.onToggle,
    required this.photoViewUrl,
  });

  final ControlReviewDetail detail;
  final bool busy;
  final VoidCallback? onToggle;
  final Future<String> Function(String reviewId, String photoId) photoViewUrl;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final d = detail;
    final r = d.review;
    final review = ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: ZSpace.md,
            runSpacing: ZSpace.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const ExcludeSemantics(
                child: CircleAvatar(child: Icon(Icons.person_outline)),
              ),
              Semantics(
                label: '${r.rating}/5',
                excludeSemantics: true,
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (var i = 1; i <= 5; i++)
                      Icon(
                        i <= r.rating ? Icons.star : Icons.star_border,
                        color: controlAmber,
                        size: 21,
                      ),
                    Text('  ${r.rating}/5', style: t.titleMedium),
                  ],
                ),
              ),
              Text(
                wireIsoStamp(r.createdAt),
                style: t.bodyMedium?.copyWith(color: z.muted),
              ),
            ],
          ),
          if ((r.comment ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: ZSpace.md),
              child: Text(r.comment!, style: t.bodyLarge),
            ),
          Wrap(
            spacing: ZSpace.sm,
            runSpacing: ZSpace.xs,
            children: [
              for (final label in [
                if (r.punctual) 'reviewCriteriaPunctual',
                if (r.quality) 'reviewCriteriaQuality',
                if (r.tidy) 'reviewCriteriaTidy',
              ])
                Chip(
                  avatar: const Icon(Icons.check, size: 16),
                  label: Text(s[label]),
                ),
            ],
          ),
          if (d.photos.isNotEmpty)
            EvidencePhotos(
              key: ValueKey('review-photos-${r.id}'),
              load: () async => [
                for (final p in d.photos)
                  EvidencePhoto(
                    id: p.id,
                    kindLabel: s['rvPhotos'],
                    sizeBytes: p.sizeBytes,
                  ),
              ],
              viewUrl: (photoId) => photoViewUrl(r.id, photoId),
              title: s['rvPhotos'],
              emptyText: s['photosEmpty'],
              errorText: s['photosError'],
              retryLabel: s['retry'],
              viewFailedText: s['photoViewFailed'],
              closeLabel: s['close'],
            ),
          const Divider(height: 32),
          Wrap(
            spacing: ZSpace.lg,
            runSpacing: ZSpace.md,
            children: [
              for (final (label, value) in [
                ('ordersThService', r.serviceTitle),
                ('spThCompany', r.partnerName),
                ('ordersThStatus', orderStatusLabel(s, d.orderStatus)),
                ('ordersThTime', formatWhen(s.lang, d.slot)),
                ('odAddress', d.address),
              ])
                if (value.isNotEmpty)
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s[label],
                        style: t.bodySmall?.copyWith(color: z.muted),
                      ),
                      Text(value, style: t.titleSmall),
                    ],
                  ),
            ],
          ),
        ],
      ),
    );
    final moderation = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ZCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(s['rvModeration'], style: t.titleMedium),
              ),
              const SizedBox(height: ZSpace.md),
              Align(
                alignment: Alignment.centerLeft,
                child: ZStatusBadge(
                  kind: r.published ? ZStatusKind.success : ZStatusKind.pending,
                  label:
                      s[r.published
                          ? 'reviewsPublishedFilter'
                          : 'reviewsPending'],
                ),
              ),
              const SizedBox(height: ZSpace.md),
              if (onToggle != null)
              OutlinedButton.icon(
                key: const Key('rv-toggle'),
                onPressed: busy ? null : onToggle,
                icon: Icon(
                  r.published
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
                label: Text(
                  s[r.published ? 'reviewUnpublish' : 'reviewPublish'],
                ),
              ),
            ],
          ),
        ),
        if (d.history.isNotEmpty) ...[
          const SizedBox(height: ZSpace.md),
          ZCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(s['rvHistory'], style: t.titleMedium),
                ),
                for (final change in d.history)
                  Padding(
                    padding: const EdgeInsets.only(top: ZSpace.md),
                    child: Wrap(
                      spacing: ZSpace.sm,
                      children: [
                        Icon(Icons.circle, size: 12, color: z.primary),
                        Text(s[change.published ? 'rvPublished' : 'rvHidden']),
                        Text(
                          formatWhen(s.lang, change.at),
                          style: t.bodySmall?.copyWith(color: z.muted),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < 850 ||
            MediaQuery.textScalerOf(context).scale(14) > 20) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              review,
              const SizedBox(height: ZSpace.md),
              moderation,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 7, child: review),
            const SizedBox(width: ZSpace.md),
            Expanded(flex: 3, child: moderation),
          ],
        );
      },
    );
  }
}
