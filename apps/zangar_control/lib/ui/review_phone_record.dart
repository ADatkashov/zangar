import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../reviews/review_insights_api.dart';
import '../reviews/reviews_api.dart';
import 'complaint_decision_dialog.dart';
import 'dispute_v31.dart' show v31Scope;
import 'localization/moderation_v31_loc.dart';
import 'localization/phone_queue_loc.dart';
import 'localization/wire_strings.dart';
import 'people_v31.dart' show PLine, PTag, PTone, outlineButton;
import 'review_v31_parts.dart' show v31Day;
import 'strings.dart';
import 'wire_errors.dart';

/// One review on a phone (Figma 127:252166): flat rows, the company's open complaint and the decision. The contract
/// carries no client name (privacy), so that row is not drawn; the specialist stands beside the company. Photos of the
/// review are shown when there are any, so that nothing is published unseen.
class ReviewPhoneRecord extends StatefulWidget {
  const ReviewPhoneRecord({
    super.key,
    required this.api,
    required this.insights,
    required this.detail,
    required this.busy,
    required this.onToggle,
    required this.onDecided,
  });
  final ReviewsApi api;
  final ReviewInsightsApi? insights;
  final ControlReviewDetail detail;
  final bool busy;
  final VoidCallback? onToggle;

  /// A decided complaint can hide the review, so the owner reads it again.
  final VoidCallback onDecided;

  @override
  State<ReviewPhoneRecord> createState() => _ReviewPhoneRecordState();
}

class _ReviewPhoneRecordState extends State<ReviewPhoneRecord> {
  ReviewComplaint? _complaint;
  bool _deciding = false;

  @override
  void initState() {
    super.initState();
    _loadComplaint();
  }

  /// The open complaint of this review, found by its order number. Without an answer nothing is claimed.
  Future<void> _loadComplaint() async {
    final r = widget.detail.review;
    try {
      final page = await widget.insights?.complaints(query: r.orderNumber);
      if (!mounted || page == null) return;
      setState(() => _complaint = page.items.where((c) => c.reviewId == r.id && (c.status == 'new' || c.status == 'in_work')).firstOrNull);
    } on Object {
      // The review and its decision do not depend on the complaint.
    }
  }

  Future<void> _decide(ReviewComplaint c) async {
    final choice = await showComplaintDecision(context, c);
    if (choice == null || !mounted) return;
    setState(() => _deciding = true);
    try {
      await widget.insights!.decide(c.id, choice.decision, resolution: choice.resolution, hideReview: choice.hideReview);
      if (mounted) widget.onDecided();
    } on Object catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(wireErrorText(context, e))));
    } finally {
      if (mounted) setState(() => _deciding = false);
    }
  }

  @override
  Widget build(BuildContext context) => v31Scope(_record);

  Widget _record(BuildContext context) {
    final z = ZV31.of(context);
    final s = Strings.of(context);
    final l = ModStrings.of(context);
    final r = widget.detail.review;
    final at = DateTime.tryParse(r.createdAt);
    final complaint = _complaint;
    final muted = ZV31Text.body.copyWith(color: z.inkMuted);
    final comment = (r.comment ?? '').trim();
    final busy = widget.busy || _deciding;
    final photos = widget.detail.photos;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            Text([r.partnerName, if ((r.specialistName ?? '').isNotEmpty) r.specialistName!].join(' · '), style: muted),
            complaint != null
                ? PTag(tone: PTone.warning, label: pq(context, 'complaint'))
                : PTag(tone: r.published ? PTone.success : PTone.neutral, label: l[r.published ? 'published' : 'notPublished']),
          ],
        ),
        PLine(pq(context, 'score'), pq(context, 'scoreOf').replaceFirst('{n}', '${r.rating}')),
        if (at != null) PLine(pq(context, 'date'), v31Day(context, at)),
        if (comment.isNotEmpty) Text('«$comment»', style: ZV31Text.body.copyWith(color: z.ink)),
        if (photos.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: EvidencePhotos(
              key: ValueKey('review-photos-${r.id}'),
              load: () async => [for (final p in photos) EvidencePhoto(id: p.id, kindLabel: s['rvPhotos'], sizeBytes: p.sizeBytes)],
              viewUrl: (photoId) => widget.api.photoViewUrl(r.id, photoId),
              title: s['rvPhotos'],
              emptyText: s['photosEmpty'],
              errorText: s['photosError'],
              retryLabel: s['retry'],
              viewFailedText: s['photoViewFailed'],
              closeLabel: s['close'],
            ),
          ),
        if (complaint != null) ...[
          const SizedBox(height: 12),
          Text(pq(context, 'companyComplaint'), style: ZV31Text.subtitle.copyWith(color: z.ink)),
          PLine(pq(context, 'reason'), WireStrings.of(context).wire('rcReason', complaint.reason)),
          if ((complaint.comment ?? '').isNotEmpty) Text(complaint.comment!, style: muted),
        ],
        const SizedBox(height: 12),
        if (widget.onToggle != null)
          r.published
              ? OutlinedButton(
                  key: const Key('rv-toggle'),
                  style: outlineButton(context),
                  onPressed: busy ? null : widget.onToggle,
                  child: Text(pq(context, 'hide')),
                )
              : FilledButton(key: const Key('rv-toggle'), onPressed: busy ? null : widget.onToggle, child: Text(s['reviewPublish'])),
        if (complaint != null && AccessScope.can(context, Perm.disputesResolve))
          TextButton(key: Key('rc-decide-${complaint.id}'), onPressed: busy ? null : () => _decide(complaint), child: Text(pq(context, 'decide'))),
      ],
    );
  }
}
