import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/disputes_api.dart';
import '../disputes/models.dart';
import 'dispute_presentation.dart';
import 'strings.dart';

/// Icon + title row used by every card of the dispute detail (ref 019).
Widget disputeCardTitle(BuildContext context, IconData icon, String title) {
  final t = Theme.of(context).textTheme;
  return Row(
    children: [
      Icon(icon, size: 19, color: const Color(0xFF7939E4)),
      const SizedBox(width: ZSpace.xs),
      Expanded(child: Text(title, style: t.titleSmall)),
    ],
  );
}

/// Label/value row of a dispute detail card.
Widget disputeInfoRow(BuildContext context, String label, String value) {
  final t = Theme.of(context).textTheme;
  final z = ZangarColors.of(context);
  return Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: t.bodyMedium?.copyWith(color: z.muted)),
        ),
        Flexible(
          child: Text(
            value,
            style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    ),
  );
}

/// «Финансовые данные» (ref 019): only the order amount is real. Commission, payout and hold status are not in the
/// dispute contract, so the card says so instead of inventing numbers.
class DisputeFinanceCard extends StatelessWidget {
  const DisputeFinanceCard({super.key, required this.dispute});
  final Dispute dispute;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ZCard(
      key: const Key('dispute-finance'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          disputeCardTitle(
            context,
            Icons.account_balance_wallet_outlined,
            s['dspFinTitle'],
          ),
          const SizedBox(height: ZSpace.sm),
          disputeInfoRow(context, s['dspCost'], disputePrice(s, dispute)),
          Text(s['dspFinNote'], style: t.bodySmall?.copyWith(color: z.muted)),
        ],
      ),
    );
  }
}

/// Evidence photos collected from the dispute thread (ref 019 / 161).
class DisputeEvidenceCard extends StatelessWidget {
  const DisputeEvidenceCard({
    super.key,
    required this.dispute,
    required this.api,
    required this.thread,
    required this.threadFailed,
  });
  final Dispute dispute;
  final DisputesApi api;
  final List<ThreadMessage>? thread;
  final bool threadFailed;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final photos = <ThreadPhoto>[];
    final seen = <String>{};
    for (final m in thread ?? const <ThreadMessage>[]) {
      for (final p in m.photos) {
        if (seen.add(p.id)) photos.add(p);
      }
    }
    return ZCard(
      key: const Key('dispute-evidence'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          disputeCardTitle(
            context,
            Icons.attach_file,
            '${s['dspEvidence']} (${photos.length})',
          ),
          const SizedBox(height: ZSpace.md),
          if (thread == null && !threadFailed)
            const ZSkeleton(height: 96)
          else if (photos.isEmpty)
            Text(
              s['dspNoMessages'],
              style: Theme.of(context).textTheme.bodySmall,
            )
          else
            EvidencePhotos(
              load: () async => [
                for (final p in photos)
                  EvidencePhoto(
                    id: p.id,
                    kindLabel: p.contentType.startsWith('image/')
                        ? s['photoEvidence']
                        : p.contentType,
                    sizeBytes: p.sizeBytes,
                  ),
              ],
              viewUrl: (photoId) => api.photoViewUrl(dispute.id, photoId),
              title: s['dspEvidence'],
              emptyText: s['dspNoMessages'],
              errorText: s['dirFailed'],
              retryLabel: s['retry'],
              viewFailedText: s['photoViewFailed'],
              closeLabel: s['close'],
            ),
        ],
      ),
    );
  }
}

/// «Ход рассмотрения» timeline (ref 019).
class DisputeTimelineCard extends StatelessWidget {
  const DisputeTimelineCard({
    super.key,
    required this.dispute,
    required this.thread,
  });
  final Dispute dispute;
  final List<ThreadMessage>? thread;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final d = dispute;
    final proMessages = [
      for (final m in thread ?? const <ThreadMessage>[])
        if (m.authorRole == 'pro') m,
    ];
    final firstPro = proMessages.isEmpty ? null : proMessages.first.createdAt;
    final steps = <(String, DateTime?, bool)>[
      (s['dspStepCreated'], d.createdAt, true),
      (s['dspStepProReply'], firstPro, firstPro != null),
      (s['dspStepReview'], firstPro ?? d.createdAt, d.isOpen),
      (s['dspStepDecision'], d.resolvedAt, !d.isOpen),
    ];
    return ZCard(
      key: const Key('dispute-timeline'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          disputeCardTitle(
            context,
            Icons.chat_bubble_outline,
            s['dspTimeline'],
          ),
          const SizedBox(height: ZSpace.md),
          for (var i = 0; i < steps.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: steps[i].$3
                        ? const Color(0xFF7939E4)
                        : Colors.transparent,
                    border: Border.all(
                      color: steps[i].$3 ? const Color(0xFF7939E4) : z.outline,
                      width: 2,
                    ),
                  ),
                  child: steps[i].$3
                      ? const Icon(Icons.check, size: 14, color: Colors.white)
                      : null,
                ),
                const SizedBox(width: ZSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        steps[i].$1,
                        style: t.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (steps[i].$2 != null)
                        Text(
                          formatWhen(s.lang, steps[i].$2!),
                          style: t.bodySmall?.copyWith(color: z.muted),
                        ),
                      if (i == steps.length - 1 &&
                          (d.resolution ?? '').isNotEmpty)
                        Text(d.resolution!, style: t.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
            if (i < steps.length - 1)
              Container(
                width: 2,
                height: 18,
                margin: const EdgeInsets.only(left: 12),
                color: z.outline,
              ),
          ],
        ],
      ),
    );
  }
}

class DisputeEssenceCard extends StatelessWidget {
  const DisputeEssenceCard({super.key, required this.dispute});
  final Dispute dispute;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final d = dispute;
    final (kind, badgeLabel) = disputeBadge(s, d);
    final narrow =
        MediaQuery.sizeOf(context).width < 600 ||
        MediaQuery.textScalerOf(context).scale(16) > 20;
    final statusBlock = Column(
      crossAxisAlignment: narrow ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      children: [
        Text(s['tableStatus'], style: t.bodySmall?.copyWith(color: z.muted)),
        const SizedBox(height: 4),
        ZStatusBadge(kind: kind, label: badgeLabel),
      ],
    );
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: const Color(0xFF7939E4).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.flag_outlined,
            color: Color(0xFF7939E4),
            size: 24,
          ),
        ),
        const SizedBox(width: ZSpace.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s['dspEssence'],
                style: t.titleSmall?.copyWith(color: z.muted),
              ),
              const SizedBox(height: 2),
              Text(
                d.description,
                key: const Key('dispute-description'),
                style: t.bodyLarge,
              ),
              Text(
                '${reasonLabel(s, d.reason)} · ${formatWhen(s.lang, d.createdAt)}',
                style: t.bodySmall?.copyWith(color: z.muted),
              ),
            ],
          ),
        ),
        if (!narrow) ...[const SizedBox(width: ZSpace.sm), statusBlock],
      ],
    );
    return ZCard(
      key: const Key('dispute-essence'),
      child: narrow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                row,
                const SizedBox(height: ZSpace.sm),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: statusBlock,
                ),
              ],
            )
          : row,
    );
  }
}

class DisputeOrderCard extends StatelessWidget {
  const DisputeOrderCard({super.key, required this.dispute});
  final Dispute dispute;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final d = dispute;
    return ZCard(
      key: const Key('dispute-order'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          disputeCardTitle(context, Icons.receipt_outlined, s['dspOrder']),
          const SizedBox(height: ZSpace.sm),
          if (d.orderNumber.isNotEmpty)
            Text(
              d.orderNumber,
              style: t.titleMedium?.copyWith(
                color: const Color(0xFF7939E4),
                fontWeight: FontWeight.w700,
              ),
            ),
          disputeInfoRow(
            context,
            s['dspService'],
            d.serviceTitle.isEmpty ? '—' : d.serviceTitle,
          ),
          disputeInfoRow(context, s['dspCost'], disputePrice(s, d)),
          disputeInfoRow(
            context,
            s['dspDoneAt'],
            d.completedAt == null
                ? (d.slot == null ? '—' : formatWhen(s.lang, d.slot!))
                : formatWhen(s.lang, d.completedAt!),
          ),
        ],
      ),
    );
  }
}

class DisputePartiesCard extends StatelessWidget {
  const DisputePartiesCard({super.key, required this.dispute});
  final Dispute dispute;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final d = dispute;
    return ZCard(
      key: const Key('dispute-parties'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          disputeCardTitle(context, Icons.people_outline, s['dspParties']),
          const SizedBox(height: ZSpace.sm),
          Row(
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor: const Color(0xFF7939E4)
                    .withValues(alpha: 0.14),
                child: Text(
                  (d.specialistName ?? '').trim().isEmpty
                      ? '—'
                      : d.specialistName!.trim().substring(0, 1),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF7939E4),
                  ),
                ),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s['dspExecutor'],
                      style: t.bodySmall?.copyWith(color: z.muted),
                    ),
                    Text(
                      d.specialistName ?? d.partnerName,
                      style: t.titleSmall,
                    ),
                    Text(
                      d.partnerName,
                      style: t.bodySmall?.copyWith(color: z.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          Text(
            s['dspPartiesNote'],
            style: t.bodySmall?.copyWith(color: z.muted),
          ),
        ],
      ),
    );
  }
}
