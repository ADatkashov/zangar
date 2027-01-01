import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../reviews/review_insights_api.dart';
import '../reviews/reviews_api.dart';
import 'localization/moderation_v31_loc.dart';
import 'localization/phone_queue_loc.dart';
import 'localization/wire_strings.dart';
import 'order_presentation.dart';
import 'paged_view.dart' show LoadFailure;
import 'phone_queue.dart';
import 'review_replies_section.dart';
import 'review_v31_parts.dart';
import 'strings.dart';

/// The phone row of a review (Figma 127:252123): order and company, the age, the rating and the client's words. The
/// contract has no client name and the list no complaint flag.
Widget phoneReviewRow(BuildContext context, ControlReview r, {required Key key, required VoidCallback onTap, String? state}) {
  final at = DateTime.tryParse(r.createdAt);
  final comment = (r.comment ?? '').trim();
  return QueueRow(
    key: key,
    over: ['№${r.orderNumber}', if (r.partnerName.isNotEmpty) r.partnerName].join(' · '),
    tag: at == null ? null : v31Age(context, at),
    title: pq(context, 'ratingTitle').replaceFirst('{n}', '${r.rating}'),
    under: [comment.isEmpty ? r.serviceTitle : '«$comment»', ?state].join(' · '),
    onTap: onTap,
  );
}

/// A review of a queue: order number and stars, service, company.
class ReviewQueueItem extends StatelessWidget {
  const ReviewQueueItem({super.key, required this.review, required this.selected, required this.onTap});
  final ControlReview review;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final at = DateTime.tryParse(review.createdAt);
    return V31QueueItem(
      overline: '№${review.orderNumber} · ${ModStrings.of(context).count('ratingOf', review.rating)}',
      title: review.serviceTitle,
      subtitle: review.partnerName,
      age: at == null ? null : v31Age(context, at),
      selected: selected,
      onTap: onTap,
    );
  }
}

/// The three columns of a review queue (frame 127:246153): [queue], the selected review and its order context. The
/// review is read once per selection and again after its publication changes.
class ReviewWorkspace extends StatelessWidget {
  const ReviewWorkspace({
    super.key,
    required this.api,
    required this.insights,
    required this.review,
    required this.queue,
    required this.busy,
    required this.publishKey,
    required this.onToggle,
    this.onNext,
    this.sideFooter,
    this.version = 0,
  });
  final ReviewsApi api;
  final ReviewInsightsApi? insights;
  final ControlReview review;
  final Widget queue;
  final bool busy;
  final Key publishKey;
  final Future<void> Function(ControlReview review) onToggle;
  final VoidCallback? onNext;
  final Widget? sideFooter;
  final int version;

  @override
  Widget build(BuildContext context) => _ReviewLoader(
    api: api,
    review: review,
    version: version,
    builder: (context, detail, error, retry) => V31Workspace(
      queue: queue,
      detail: _ReviewPane(
        api: api,
        review: review,
        detail: detail,
        error: error,
        retry: retry,
        busy: busy,
        publishKey: publishKey,
        onToggle: onToggle,
        onNext: onNext,
      ),
      side: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ..._context(context, api, insights, review, detail),
            ?sideFooter,
          ],
        ),
      ),
    ),
  );
}

/// The review and its context in one column, for narrow layouts.
class ReviewRecord extends StatelessWidget {
  const ReviewRecord({
    super.key,
    required this.api,
    required this.insights,
    required this.review,
    required this.publishKey,
    required this.onToggle,
  });
  final ReviewsApi api;
  final ReviewInsightsApi? insights;
  final ControlReview review;
  final Key publishKey;
  final Future<void> Function(ControlReview review) onToggle;

  @override
  Widget build(BuildContext context) => _ReviewLoader(
    api: api,
    review: review,
    builder: (context, detail, error, retry) => _ReviewPane(
      api: api,
      review: review,
      detail: detail,
      error: error,
      retry: retry,
      busy: false,
      publishKey: publishKey,
      onToggle: onToggle,
      extra: _context(context, api, insights, review, detail),
    ),
  );
}

class _ReviewLoader extends StatefulWidget {
  const _ReviewLoader({required this.api, required this.review, required this.builder, this.version = 0});
  final int version;
  final ReviewsApi api;
  final ControlReview review;
  final Widget Function(BuildContext context, ControlReviewDetail? detail, Object? error, VoidCallback retry) builder;

  @override
  State<_ReviewLoader> createState() => _ReviewLoaderState();
}

class _ReviewLoaderState extends State<_ReviewLoader> {
  ControlReviewDetail? _detail;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_ReviewLoader old) {
    super.didUpdateWidget(old);
    if (old.review.id != widget.review.id) _detail = null;
    if (old.review.id != widget.review.id || old.review.published != widget.review.published || old.version != widget.version) {
      _load();
    }
  }

  Future<void> _load() async {
    final id = widget.review.id;
    try {
      final detail = await widget.api.review(id);
      if (mounted && id == widget.review.id) {
        setState(() {
          _detail = detail;
          _error = null;
        });
      }
    } on Object catch (e) {
      if (mounted && id == widget.review.id) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _detail, _error, () {
    setState(() => _error = null);
    _load();
  });
}

class _ReviewPane extends StatelessWidget {
  const _ReviewPane({
    required this.api,
    required this.review,
    required this.detail,
    required this.error,
    required this.retry,
    required this.busy,
    required this.publishKey,
    required this.onToggle,
    this.onNext,
    this.extra = const [],
  });
  final ReviewsApi api;
  final ControlReview review;
  final ControlReviewDetail? detail;
  final Object? error;
  final VoidCallback retry;
  final bool busy;
  final Key publishKey;
  final Future<void> Function(ControlReview review) onToggle;
  final VoidCallback? onNext;
  final List<Widget> extra;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final l = ModStrings.of(context);
    final c = v31Of(context);
    final r = review;
    final at = DateTime.tryParse(r.createdAt);
    final marks = [
      (r.punctual, s['reviewCriteriaPunctual']),
      (r.quality, s['reviewCriteriaQuality']),
      (r.tidy, s['reviewCriteriaTidy']),
    ];
    final unmarked = [for (final (on, label) in marks) if (!on) label];
    final photos = detail?.photos ?? const <({String id, int sizeBytes})>[];
    final rating = '${r.rating}${Localizations.localeOf(context).languageCode == 'en' ? '.' : ','}0';
    return V31Record(
      actions: [
        Wrap(
          alignment: WrapAlignment.end,
          spacing: ZSpace.sm,
          runSpacing: ZSpace.xs,
          children: [
            if (onNext != null)
              TextButton.icon(
                key: const Key('rv-queue-next'),
                style: v31Button(context),
                onPressed: onNext,
                icon: const Icon(Icons.arrow_forward, size: 20),
                label: Text(l['next']),
              ),
            if (AccessScope.can(context, Perm.disputesResolve))
              if (r.published)
                OutlinedButton.icon(
                  key: publishKey,
                  style: v31Button(context, foreground: c.ink, outlined: true, width: 200),
                  onPressed: busy ? null : () => onToggle(r),
                  icon: const Icon(Icons.visibility_off_outlined, size: 20),
                  label: Text(s['reviewUnpublish']),
                )
              else
                FilledButton.icon(
                  key: publishKey,
                  style: v31Button(context, width: 200),
                  onPressed: busy ? null : () => onToggle(r),
                  icon: const Icon(Icons.check, size: 20),
                  label: Text(s['reviewPublish']),
                ),
          ],
        ),
      ],
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: ZSpace.sm,
          runSpacing: 4,
          children: [
            Text(r.serviceTitle, style: ZV31Text.title.copyWith(color: c.ink)),
            V31Tag(label: l[r.published ? 'published' : 'notPublished'], tone: r.published ? V31Tone.success : V31Tone.neutral),
          ],
        ),
        const SizedBox(height: ZSpace.xs),
        Wrap(
          spacing: ZSpace.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(
              label: '${r.rating}/5',
              excludeSemantics: true,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.star, size: 16, color: c.warningFg),
                  const SizedBox(width: 4),
                  Text(rating, style: ZV31Text.captionStrong.copyWith(color: c.ink)),
                ],
              ),
            ),
            Text(
              [l.count('orderTitle', r.orderNumber), r.partnerName, if (at != null) v31Day(context, at)].join(' · '),
              style: ZV31Text.caption.copyWith(color: c.inkMuted),
            ),
          ],
        ),
        if ((r.comment ?? '').isNotEmpty) ...[
          const SizedBox(height: ZSpace.xs),
          Text('«${r.comment}»', style: ZV31Text.subtitle.copyWith(color: c.ink)),
        ],
        const SizedBox(height: ZSpace.sm),
        Wrap(
          spacing: ZSpace.xs,
          runSpacing: ZSpace.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final (on, label) in marks)
              if (on) V31Tag(label: label, tone: V31Tone.success, icon: Icons.check_circle_outline),
            if (unmarked.isNotEmpty)
              Text(l.count('notMarked', unmarked.join(', ')), style: ZV31Text.caption.copyWith(color: c.inkMuted)),
          ],
        ),
        if (error != null) LoadFailure(error: error!, onRetry: retry),
        if (detail == null && error == null) const Padding(padding: EdgeInsets.only(top: ZSpace.md), child: ZSkeleton(height: 96)),
        if (photos.isNotEmpty) ...[
          const SizedBox(height: ZSpace.md),
          EvidencePhotos(
            key: ValueKey('queue-photos-${r.id}'),
            load: () async => [for (final p in photos) EvidencePhoto(id: p.id, kindLabel: s['rvPhotos'], sizeBytes: p.sizeBytes)],
            viewUrl: (photoId) => api.photoViewUrl(r.id, photoId),
            title: l['reviewPhotos'],
            emptyText: s['photosEmpty'],
            errorText: s['photosError'],
            retryLabel: s['retry'],
            viewFailedText: s['photoViewFailed'],
            closeLabel: s['close'],
          ),
        ],
        ...extra,
      ],
    );
  }
}

/// Order, complaints, replies and moderation history of a review.
List<Widget> _context(
  BuildContext context,
  ReviewsApi api,
  ReviewInsightsApi? insights,
  ControlReview r,
  ControlReviewDetail? d,
) {
  final s = Strings.of(context);
  final l = ModStrings.of(context);
  return [
    V31Heading(l.count('orderTitle', r.orderNumber)),
    V31Line(l['service'], r.serviceTitle),
    if (d != null) ...[
      V31Line(l['status'], orderStatusLabel(s, d.orderStatus)),
      V31Line(l['visit'], v31Moment(context, d.slot)),
      if (d.address.isNotEmpty) V31Line(l['address'], d.address),
    ],
    if (insights != null) ...[
      const SizedBox(height: ZSpace.md),
      _ReviewComplaintsOf(key: ValueKey('complaints-${r.id}'), api: insights, review: r),
      ReviewRepliesSection(key: ValueKey('replies-${r.id}'), api: insights, reviewId: r.id),
    ],
    if (d != null && d.history.isNotEmpty) ...[
      const SizedBox(height: ZSpace.md),
      V31Heading(s['rvHistory']),
      for (final change in d.history)
        V31TimelineItem(
          label: s[change.published ? 'rvPublished' : 'rvHidden'],
          step: V31Step.done,
          time: v31Moment(context, change.at),
        ),
    ],
  ];
}

/// Complaints filed about one review, found by its order number.
class _ReviewComplaintsOf extends StatefulWidget {
  const _ReviewComplaintsOf({super.key, required this.api, required this.review});
  final ReviewInsightsApi api;
  final ControlReview review;

  @override
  State<_ReviewComplaintsOf> createState() => _ReviewComplaintsOfState();
}

class _ReviewComplaintsOfState extends State<_ReviewComplaintsOf> {
  late final Future<ComplaintPage> _load = widget.api.complaints(query: widget.review.orderNumber);

  @override
  Widget build(BuildContext context) {
    final l = ModStrings.of(context);
    final w = WireStrings.of(context);
    final c = v31Of(context);
    return FutureBuilder<ComplaintPage>(
      future: _load,
      builder: (context, snap) {
        // Without an answer nothing is claimed about complaints.
        if (!snap.hasData) return const SizedBox.shrink();
        final own = [for (final x in snap.requireData.items) if (x.reviewId == widget.review.id) x];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            V31Heading(l['complaints']),
            if (own.isEmpty)
              Text(l['noComplaints'], style: ZV31Text.caption.copyWith(color: c.inkMuted))
            else
              for (final x in own) V31Line('${x.number} · ${w.wire('rcReason', x.reason)}', w.wire('rcSt', x.status)),
          ],
        );
      },
    );
  }
}

