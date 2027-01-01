import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../disputes/dispute_cases_api.dart';
import '../../disputes/disputes_api.dart';
import '../../disputes/models.dart';
import '../../orders/orders_api.dart';
import '../amount_format.dart';
import '../order_presentation.dart';
import '../dispute_cards.dart';
import '../dispute_v31.dart';
import '../localization/dispute_v31_loc.dart';
import '../localization/loc.dart';
import '../strings.dart';
import 'dispute_rows.dart';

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
  slot: d.slot,
);

/// Money of the order from its captured payment. Commission, payout and hold status are not part of it.
class CaseFinanceCard extends StatelessWidget {
  const CaseFinanceCard({super.key, required this.detail, this.offered});
  final DisputeCaseDetail detail;

  /// The latest amount proposed on the order that was not withdrawn.
  final int? offered;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final s = Strings.of(context);
    final p = detail.payment;
    final muted = ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted);
    return Column(
      key: const Key('dispute-finance'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        V31Line(dv(context, 'orderStatus'), orderStatusLabel(s, detail.orderStatus)),
        if (offered != null) V31Line(dv(context, 'offered'), formatTenge(offered!)),
        if (p == null)
          Text(l['op.dsp.noPayment'], style: muted)
        else if (p.mode == 'direct') ...[
          disputeInfoRow(context, l['pay.filter.mode'], l['pay.dsp.direct']),
          disputeInfoRow(context, l['pay.dsp.paid'], formatTenge(p.amountTenge)),
          disputeInfoRow(context, l['pay.dsp.returned'], formatTenge(p.refundedTenge)),
          disputeInfoRow(context, l['op.refundable'], formatTenge(p.refundableTenge)),
          Text(l['pay.notice'], style: muted),
        ] else ...[
          disputeInfoRow(context, l['op.dsp.paid'], formatTenge(p.amountTenge)),
          disputeInfoRow(context, l['op.dsp.refunded'], formatTenge(p.refundedTenge)),
          disputeInfoRow(context, l['op.refundable'], formatTenge(p.refundableTenge)),
        ],
        if (p != null && p.mode != 'direct') Text(l['op.dsp.noHold'], style: muted),
        const SizedBox(height: 12),
        V31Heading(dv(context, 'parties')),
        V31Line(dv(context, 'atClient'), '${detail.clientDisputes}'),
        V31Line(dv(context, 'atCompany'), '${detail.partnerDisputes}'),
      ],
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
        dv(context, 'evCompany'),
        [
          for (final e in detail.evidence)
            if (e.authorRole == 'business') e,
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
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.copyWith(
          titleMedium: ZV31Text.captionStrong.copyWith(color: ZV31.of(context).inkMuted),
        ),
      ),
      child: Column(
        key: const Key('dispute-evidence'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (detail.evidence.isEmpty) Text(l['op.dsp.evNone'], style: Theme.of(context).textTheme.bodySmall),
          for (final (title, items) in groups)
            if (items.isNotEmpty) ...[
              EvidencePhotos(
                key: Key('evidence-$title'),
                load: () async => [
                  for (final e in items)
                    EvidencePhoto(
                      id: e.photoId,
                      kindLabel: e.contentType.startsWith('image/') ? s['photoEvidence'] : e.contentType,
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

/// Estimates and extra work of the order, oldest first, with what happened to each.
class CaseOffersCard extends StatelessWidget {
  const CaseOffersCard({super.key, required this.items, required this.failed, required this.onRetry});
  final List<ControlEstimate>? items;
  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final list = items;
    if (list == null) {
      return failed
          ? Row(
              key: const Key('dispute-offers-error'),
              children: [
                Expanded(
                  child: Text(dv(context, 'offersFailed'), style: ZV31Text.body.copyWith(color: z.dangerFg)),
                ),
                TextButton(onPressed: onRetry, child: Text(s['retry'])),
              ],
            )
          : const ZSkeleton(height: 72);
    }
    return V31Message(
      key: const Key('dispute-offers'),
      author: dv(context, 'offers'),
      body: list.isEmpty
          ? dv(context, 'noOffers')
          : [
              for (final e in list)
                [
                  formatTenge(e.amountTenge),
                  if (e.kind == 'extra') dv(context, 'extra'),
                  dv(context, isOperatorAmount(e) ? 'byOperator' : (e.status == 'rejected' ? 'declined' : e.status)),
                  formatWhen(s.lang, e.createdAt),
                ].join(' · '),
            ].join('\n'),
    );
  }
}

/// The amount an operator set by deciding a dispute: the service stores it as an approved estimate under this title.
bool isOperatorAmount(ControlEstimate e) => e.status == 'approved' && e.title == 'Решение оператора';
