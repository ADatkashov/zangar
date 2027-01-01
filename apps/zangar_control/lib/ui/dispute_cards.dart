import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/disputes_api.dart';
import '../disputes/models.dart';
import 'dispute_presentation.dart';
import 'dispute_v31.dart';
import 'localization/dispute_v31_loc.dart';
import 'strings.dart';

/// Title of a block of the dispute detail.
Widget disputeCardTitle(BuildContext context, String title) => V31Heading(title);

/// Label/value row of a dispute detail block.
Widget disputeInfoRow(BuildContext context, String label, String value) => V31Line(label, value);

/// «Финансовые данные» (ref 019): only the order amount is real. Commission, payout and hold status are not in the
/// dispute contract, so the block says so instead of inventing numbers.
class DisputeFinanceCard extends StatelessWidget {
  const DisputeFinanceCard({super.key, required this.dispute});
  final Dispute dispute;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      key: const Key('dispute-finance'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        disputeCardTitle(context, s['dspFinTitle']),
        disputeInfoRow(context, s['dspCost'], disputePrice(s, dispute)),
        Text(s['dspFinNote'], style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted)),
      ],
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
    return Column(
      key: const Key('dispute-evidence'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (thread == null && !threadFailed)
          const ZSkeleton(height: 72)
        else if (photos.isNotEmpty)
          EvidencePhotos(
            load: () async => [
              for (final p in photos)
                EvidencePhoto(
                  id: p.id,
                  kindLabel: p.contentType.startsWith('image/') ? s['photoEvidence'] : p.contentType,
                  sizeBytes: p.sizeBytes,
                ),
            ],
            viewUrl: (photoId) => api.photoViewUrl(dispute.id, photoId),
            title: '${s['dspEvidence']} (${photos.length})',
            emptyText: s['dspNoMessages'],
            errorText: s['dirFailed'],
            retryLabel: s['retry'],
            viewFailedText: s['photoViewFailed'],
            closeLabel: s['close'],
          ),
      ],
    );
  }
}

/// «Ход рассмотрения» timeline (ref 019).
class DisputeTimelineCard extends StatelessWidget {
  const DisputeTimelineCard({super.key, required this.dispute, required this.thread});
  final Dispute dispute;
  final List<ThreadMessage>? thread;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final d = dispute;
    DateTime? firstPro;
    for (final m in thread ?? const <ThreadMessage>[]) {
      if (m.authorRole == 'pro') {
        firstPro = m.createdAt;
        break;
      }
    }
    return Column(
      key: const Key('dispute-timeline'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        disputeCardTitle(context, s['dspTimeline']),
        V31Step(label: s['dspStepCreated'], done: true, time: formatWhen(s.lang, d.createdAt)),
        V31Step(
          label: s['dspStepProReply'],
          done: firstPro != null,
          time: firstPro == null ? null : formatWhen(s.lang, firstPro),
        ),
        V31Step(
          label: s['dspStepDecision'],
          done: !d.isOpen,
          current: d.isOpen,
          time: d.resolvedAt == null ? null : formatWhen(s.lang, d.resolvedAt!),
          note: (d.resolution ?? '').isEmpty ? null : d.resolution,
        ),
      ],
    );
  }
}

/// The status of a dispute as a `V3/StatusTag`.
class DisputeStatusTag extends StatelessWidget {
  const DisputeStatusTag({super.key, required this.dispute});
  final Dispute dispute;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final (_, label) = disputeBadge(s, dispute);
    final (tone, icon) = switch (dispute.status) {
      DisputeStatus.open => (V31Tone.warning, Icons.schedule),
      DisputeStatus.resolved => (V31Tone.success, Icons.check_circle_outline),
      DisputeStatus.rejected => (V31Tone.danger, Icons.cancel_outlined),
      DisputeStatus.cancelled => (V31Tone.neutral, Icons.remove_circle_outline),
    };
    return V31Tag(
      label: dispute.status == DisputeStatus.open ? dv(context, 'tagOpen') : label,
      icon: icon,
      tone: tone,
    );
  }
}

/// Subject, context line and the customer's claim: the head of the record.
class DisputeEssenceCard extends StatelessWidget {
  const DisputeEssenceCard({super.key, required this.dispute, this.openedBy});
  final Dispute dispute;

  /// consumer or business; unknown before the card is read.
  final String? openedBy;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final d = dispute;
    final meta = [
      reasonLabel(s, d.reason),
      if (openedBy != null) dv(context, openedBy == 'business' ? 'openedCompany' : 'openedClient'),
      if (d.partnerName.isNotEmpty) d.partnerName,
      if ((d.specialistName ?? '').isNotEmpty) d.specialistName!,
      if (d.slot != null) '${dv(context, 'visit')} ${formatWhen(s.lang, d.slot!)}',
      '${s['opened']} ${formatWhen(s.lang, d.createdAt)}',
    ].join(' · ');
    return Column(
      key: const Key('dispute-essence'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Text(
              d.serviceTitle.isEmpty ? reasonLabel(s, d.reason) : d.serviceTitle,
              style: ZV31Text.title.copyWith(color: z.ink),
            ),
            DisputeStatusTag(dispute: d),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          meta,
          key: const Key('dispute-reason'),
          style: ZV31Text.caption.copyWith(color: z.inkMuted),
        ),
        if (d.description.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            '«${d.description}»',
            key: const Key('dispute-description'),
            style: ZV31Text.body.copyWith(color: z.ink),
          ),
        ],
      ],
    );
  }
}

/// «Заказ №…»: what the dispute data says about the order.
class DisputeOrderCard extends StatelessWidget {
  const DisputeOrderCard({super.key, required this.dispute, this.slotOnly = false});
  final Dispute dispute;

  /// The dispute card carries only the visit slot, no completion time.
  final bool slotOnly;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final d = dispute;
    final done = d.completedAt ?? d.slot;
    return Column(
      key: const Key('dispute-order'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        disputeCardTitle(context, '${s['dspOrder']} ${d.orderNumber.isEmpty ? '' : '№${d.orderNumber}'}'.trim()),
        if (d.partnerName.isNotEmpty) V31Line(dv(context, 'company'), d.partnerName),
        if ((d.specialistName ?? '').isNotEmpty) V31Line(dv(context, 'specialist'), d.specialistName!),
        V31Line(s['dspService'], d.serviceTitle.isEmpty ? '—' : d.serviceTitle),
        V31Line(s['dspCost'], disputePrice(s, d)),
        V31Line(slotOnly ? dv(context, 'visitAt') : s['dspDoneAt'], done == null ? '—' : formatWhen(s.lang, done)),
      ],
    );
  }
}
