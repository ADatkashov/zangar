import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../disputes/dispute_cases_api.dart';
import '../../disputes/disputes_api.dart';
import '../../disputes/models.dart';
import '../amount_format.dart';
import '../dispute_cards.dart';
import '../localization/loc.dart';
import '../strings.dart';
import 'dispute_cases_view.dart';

/// The dispute of the card, merged over what the queue already showed.
Dispute disputeFromCase(DisputeCaseDetail d) => Dispute(
  id: d.id,
  bookingId: d.bookingId,
  reason: d.reason,
  description: d.description,
  status: disputeStatusOf(d.status),
  resolution: d.resolution,
  createdAt: d.createdAt.toLocal(),
  resolvedAt: d.resolvedAt?.toLocal(),
  orderNumber: d.orderNumber,
  serviceTitle: d.serviceTitle,
  partnerName: d.partnerName,
  specialistName: d.specialistName,
  priceType: d.priceType,
  priceFrom: d.priceFrom,
  currency: d.currency,
  slot: d.slot?.toLocal(),
);

/// «Финансовые данные» (ref 019) from the order's captured payment. Commission, payout and hold status are not part of it.
class CaseFinanceCard extends StatelessWidget {
  const CaseFinanceCard({super.key, required this.detail});
  final DisputeCaseDetail detail;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final p = detail.payment;
    final muted = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: ZangarColors.of(context).muted);
    return ZCard(
      key: const Key('dispute-finance'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          disputeCardTitle(
            context,
            Icons.account_balance_wallet_outlined,
            Strings.of(context)['dspFinTitle'],
          ),
          const SizedBox(height: ZSpace.sm),
          if (p == null)
            Text(l['op.dsp.noPayment'], style: muted)
          else if (p.mode == 'direct') ...[
            disputeInfoRow(context, l['pay.filter.mode'], l['pay.dsp.direct']),
            disputeInfoRow(context, l['pay.dsp.paid'], formatTenge(p.amountTenge)),
            disputeInfoRow(context, l['pay.dsp.returned'], formatTenge(p.refundedTenge)),
            disputeInfoRow(context, l['op.refundable'], formatTenge(p.refundableTenge)),
            Text(l['pay.notice'], style: muted),
          ] else ...[
            disputeInfoRow(
              context,
              l['op.dsp.paid'],
              formatTenge(p.amountTenge),
            ),
            disputeInfoRow(
              context,
              l['op.dsp.refunded'],
              formatTenge(p.refundedTenge),
            ),
            disputeInfoRow(
              context,
              l['op.refundable'],
              formatTenge(p.refundableTenge),
            ),
          ],
          if (p?.mode != 'direct') Text(l['op.dsp.noHold'], style: muted),
          disputeInfoRow(
            context,
            l['op.dsp.clientCount'],
            '${detail.clientDisputes}',
          ),
          disputeInfoRow(
            context,
            l['op.dsp.partnerCount'],
            '${detail.partnerDisputes}',
          ),
        ],
      ),
    );
  }
}

/// Evidence photos split by author (refs 019/161), from the card's evidence list. No video, documents or downloads.
class CaseEvidenceCard extends StatelessWidget {
  const CaseEvidenceCard({super.key, required this.detail, required this.api});
  final DisputeCaseDetail detail;
  final DisputesApi api;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    final groups = [
      (
        l['op.dsp.evClient'],
        [
          for (final e in detail.evidence)
            if (e.authorRole == 'consumer') e,
        ],
      ),
      (
        l['op.dsp.evPro'],
        [
          for (final e in detail.evidence)
            if (e.authorRole == 'pro') e,
        ],
      ),
      (
        l['op.dsp.evControl'],
        [
          for (final e in detail.evidence)
            if (e.authorRole == 'control') e,
        ],
      ),
    ];
    return ZCard(
      key: const Key('dispute-evidence'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          disputeCardTitle(
            context,
            Icons.attach_file,
            '${s['dspEvidence']} (${detail.evidence.length})',
          ),
          const SizedBox(height: ZSpace.sm),
          if (detail.evidence.isEmpty)
            Text(
              l['op.dsp.evNone'],
              style: Theme.of(context).textTheme.bodySmall,
            ),
          for (final (title, items) in groups)
            if (items.isNotEmpty) ...[
              EvidencePhotos(
                key: Key('evidence-$title'),
                load: () async => [
                  for (final e in items)
                    EvidencePhoto(
                      id: e.photoId,
                      kindLabel: e.contentType.startsWith('image/')
                          ? s['photoEvidence']
                          : e.contentType,
                      sizeBytes: e.sizeBytes,
                    ),
                ],
                viewUrl: (photoId) => api.photoViewUrl(detail.id, photoId),
                title: '$title (${items.length})',
                emptyText: l['op.dsp.evNone'],
                errorText: s['dirFailed'],
                retryLabel: s['retry'],
                viewFailedText: s['photoViewFailed'],
                closeLabel: s['close'],
              ),
              const SizedBox(height: ZSpace.sm),
            ],
        ],
      ),
    );
  }
}
