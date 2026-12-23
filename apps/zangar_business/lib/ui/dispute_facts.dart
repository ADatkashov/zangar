import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'dispute_photos.dart';
import 'strings.dart';

import 'dispute_labels.dart' show disputeReasonLabel;

class DisputeFacts extends StatelessWidget {
  const DisputeFacts({
    super.key,
    required this.messages,
    required this.reason,
    required this.description,
    required this.createdAt,
    required this.evidence,
    required this.thumbnail,
    required this.onFiles,
    required this.onComment,
  });

  final List<ThreadMessage>? messages;
  final String reason;
  final String description;
  final DateTime createdAt;
  final List<ThreadPhoto> evidence;
  final DisputeThumbnailBuilder thumbnail;
  final VoidCallback onFiles;
  final VoidCallback? onComment;

  Widget _factRow(BuildContext context, IconData icon, String label, String value) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF), borderRadius: BorderRadius.circular(999)),
            child: Icon(icon, color: const Color(0xFF7025EF), size: 20),
          ),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Text(label, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final consumer = messages?.where((m) => m.authorRole == 'consumer').firstOrNull;
    final business = messages?.where((m) => m.authorRole == 'business').lastOrNull;
    Widget positionCard(String actor, ThreadMessage m, IconData icon) => ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Icon(icon, color: const Color(0xFF7025EF), size: 19),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Text(actor, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
              ),
              Text(formatDayTime(s, m.createdAt), style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
            ],
          ),
          const SizedBox(height: ZSpace.xs),
          Text(m.body),
        ],
      ),
    );
    return ListView(
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Text(s['disputeEssence'], style: theme.textTheme.titleMedium?.copyWith(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: ZSpace.sm),
        ZCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: dark ? const Color(0xFF3A2430) : const Color(0xFFFDECEC),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Icon(Icons.error_outline, color: Color(0xFFE5484D), size: 20),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          disputeReasonLabel(s, reason),
                          key: const Key('dispute-reason'),
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        if (description.isNotEmpty) Text(description, style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.sm),
              Divider(height: 1, color: colors.outline.withValues(alpha: 0.5)),
              _factRow(context, Icons.person_outline, s['disputeInitiator'], s['disputeInitiatorClient']),
              _factRow(context, Icons.calendar_month_outlined, s['disputeDate'], formatDayTime(s, createdAt)),
            ],
          ),
        ),
        const SizedBox(height: ZSpace.md),
        Text(s['disputeEvidence'], style: theme.textTheme.titleMedium?.copyWith(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: ZSpace.sm),
        ZCard(
          child: evidence.isEmpty
              ? Text(s['disputeNoFiles'], style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted))
              : Row(
                  children: [
                    for (final photo in evidence.take(3)) ...[
                      thumbnail(photo, key: Key('dispute-evidence-${photo.id}')),
                      const SizedBox(width: ZSpace.sm),
                    ],
                    if (evidence.length > 3)
                      Material(
                        color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EEFB),
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          key: const Key('dispute-evidence-more'),
                          borderRadius: BorderRadius.circular(14),
                          onTap: onFiles,
                          child: SizedBox(
                            width: 84,
                            height: 84,
                            child: Center(
                              child: Text(
                                '+${evidence.length - 3}',
                                style: theme.textTheme.titleMedium?.copyWith(color: const Color(0xFF7025EF), fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
        if (consumer != null || business != null) ...[
          const SizedBox(height: ZSpace.md),
          Text(s['disputePositions'], style: theme.textTheme.titleMedium?.copyWith(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: ZSpace.sm),
          if (consumer != null) positionCard(s['disputeClientActor'], consumer, Icons.person_outline),
          if (consumer != null && business != null) const SizedBox(height: ZSpace.sm),
          if (business != null) positionCard(s['disputeCompanyActor'], business, Icons.apartment_outlined),
        ],
        if (onComment != null) ...[
          const SizedBox(height: ZSpace.md),
          OutlinedButton.icon(
            key: const Key('dispute-add-comment'),
            onPressed: onComment,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: ZSpace.md),
              foregroundColor: const Color(0xFF7025EF),
              side: const BorderSide(color: Color(0xFF7025EF)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: const Icon(Icons.chat_bubble_outline),
            label: Text(s['disputeAddComment']),
          ),
        ],
      ],
    );
  }
}
