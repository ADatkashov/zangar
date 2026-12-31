import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_status.dart' show statusLabel;
import 'pro_chrome.dart';
import 'review_card.dart';
import 'strings.dart';

/// «11 декабря 2026, 16:45» - the long review date of ref 62.
String reviewDateTime(String lang, DateTime t) {
  String p(int n) => n.toString().padLeft(2, '0');
  return '${formatDayLong(lang, t)} ${t.year}, ${p(t.hour)}:${p(t.minute)}';
}

/// Ref 62: order card, the review (date, stars, score, text, criteria) and the
/// jump to the order. Not rendered because the Pro contract has no field for
/// them: reviewer name/avatar (client identity is hidden), review photos, the
/// master's reply and a message-to-client action.
class ReviewDetailsScreen extends StatelessWidget {
  const ReviewDetailsScreen({
    super.key,
    required this.review,
    required this.onOpenJob,
  });

  final ProReview review;
  final void Function(String bookingId) onOpenJob;

  Widget _orderCard(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final r = review;
    final tile = Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: ProPalette.tile(dark),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(Icons.build_outlined, color: z.primary, size: 24),
    );
    final title = Text(
      r.orderNumber == null
          ? r.serviceTitle
          : s['orderNumberTitle'].replaceAll('{n}', r.orderNumber!),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    );
    final subtitle = r.orderNumber == null
        ? null
        : Text(
            r.serviceTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.bodyMedium?.copyWith(color: z.muted),
          );
    final pill = ProStatusPill(
      status: JobStatus.completed,
      label: statusLabel(s, JobStatus.completed),
    );
    final chevron = Icon(Icons.chevron_right, color: z.muted, size: 24);
    return ZCard(
      child: InkWell(
        key: const Key('review-order-card'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => onOpenJob(r.bookingId),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Narrow phones (the ref canvas is 369dp): the pill drops to the
              // subtitle line so the order number never truncates mid-word.
              if (constraints.maxWidth < 380) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        tile,
                        const SizedBox(width: 12),
                        Expanded(child: title),
                        chevron,
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(child: subtitle ?? const SizedBox.shrink()),
                        pill,
                      ],
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  tile,
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [title, ?subtitle],
                    ),
                  ),
                  pill,
                  const SizedBox(width: 4),
                  chevron,
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _criteria(Strings s) {
    final r = review;
    Widget chip(String label, bool value) => Chip(
      avatar: Icon(value ? Icons.check : Icons.remove, size: 16),
      // Yes/no is otherwise conveyed by the avatar glyph alone.
      label: Text(
        label,
        semanticsLabel: '$label: ${s[value ? 'a11yYes' : 'a11yNo']}',
        style: const TextStyle(fontSize: 13),
      ),
      visualDensity: VisualDensity.compact,
    );
    return Wrap(
      spacing: ZSpace.xs,
      runSpacing: 0,
      children: [
        if (r.punctual != null) chip(s['critPunctual'], r.punctual!),
        if (r.quality != null) chip(s['critQuality'], r.quality!),
        if (r.tidy != null) chip(s['critTidy'], r.tidy!),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final r = review;
    final comment = r.comment?.trim() ?? '';
    final hasCriteria =
        r.punctual != null || r.quality != null || r.tidy != null;
    return Scaffold(
      appBar: AppBar(title: Text(s['reviewDetails'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          _orderCard(context),
          const SizedBox(height: ZSpace.md),
          ZCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            reviewDateTime(s.lang, r.createdAt),
                            style: t.bodySmall?.copyWith(color: z.muted),
                          ),
                          const SizedBox(height: 6),
                          starsRow(s, r.rating, size: 20),
                        ],
                      ),
                    ),
                    ExcludeSemantics(
                      child: Text(
                        ratingText(s, r.rating),
                        style: TextStyle(
                          fontFamily: zV31FontFamily,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: z.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                if (!r.published) ...[
                  const SizedBox(height: ZSpace.xs),
                  ZStatusBadge(
                    kind: ZStatusKind.pending,
                    label: s['notPublished'],
                  ),
                ],
                if (comment.isNotEmpty) ...[
                  const SizedBox(height: ZSpace.sm),
                  Text(comment, style: t.bodyMedium?.copyWith(fontSize: 15, height: 1.45)),
                ],
                if (hasCriteria) ...[
                  const Divider(height: ZSpace.lg),
                  Text(s['criteria'], style: t.titleSmall),
                  const SizedBox(height: ZSpace.xs),
                  _criteria(s),
                ],
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          FilledButton.icon(
            key: const Key('review-to-job'),
            onPressed: () => onOpenJob(r.bookingId),
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.chevron_right, size: 22),
            label: Text(s['toJob']),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
