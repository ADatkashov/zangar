import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import 'amount_format.dart';
import 'strings.dart';

import 'finance_display.dart';

Future<void> showPaymentDetails(BuildContext context, ControlOrdersApi api, Strings s, ControlPayment p) async {
  final t = Theme.of(context).textTheme;
  final z = ZangarColors.of(context);
  Widget fact(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: t.bodyMedium?.copyWith(color: z.muted)),
        ),
        Flexible(
          fit: FlexFit.tight,
          child: Text(
            value,
            style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    ),
  );
  String kindLabel(String kind) => switch (kind) {
    'partner_payable' => s['payKindPartner'],
    'platform_commission' => s['payKindCommission'],
    'commission_reversal' => '− ${s['payKindCommission']}',
    'partner_clawback' => s['payKindClawback'],
    _ => kind,
  };
  Widget card(Widget child) => ZCard(child: child);
  final summary = card(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ZStatusBadge(kind: paymentStatusKind(p.status), label: paymentStatusLabel(s, p.status)),
            const SizedBox(width: ZSpace.sm),
            if (p.createdAt != null)
              Expanded(
                child: Text(
                  formatWhen(s.lang, p.createdAt!),
                  style: t.bodyMedium?.copyWith(color: z.muted),
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
        const SizedBox(height: ZSpace.sm),
        Text(formatTenge(p.amountTenge), style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: ZSpace.xs),
        SelectableText(p.intentId, style: t.bodySmall?.copyWith(color: z.muted)),
        const SizedBox(height: ZSpace.sm),
        fact(s['finThCommission'], formatTenge(p.commissionTenge)),
        fact(s['payRefunded'], formatTenge(p.refundedTenge)),
        fact(s['payProvider'], p.provider),
        Text(s['finLedgerNotice'], style: t.bodySmall?.copyWith(color: z.muted)),
      ],
    ),
  );
  final order = card(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s['ordersThNumber'], style: t.titleMedium),
        const SizedBox(height: ZSpace.sm),
        if (p.orderNumber.isNotEmpty)
          Text(p.orderNumber, style: t.titleMedium?.copyWith(color: Theme.of(context).colorScheme.primary)),
        Text(p.serviceTitle, style: t.bodyLarge),
        const SizedBox(height: ZSpace.sm),
        fact(s['spThCompany'], p.partnerName),
        fact(s['finThAmount'], formatTenge(p.amountTenge)),
      ],
    ),
  );
  final history = card(
    FutureBuilder<OrderSettlement>(
      key: Key('fin-settlement-${p.intentId}'),
      future: api.settlement(p.intentId),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const ZSkeleton(height: 64);
        final st = snapshot.data;
        if (snapshot.hasError || st == null) {
          return Text(
            s['dirFailed'],
            key: const Key('fin-settlement-error'),
            style: t.bodyMedium?.copyWith(color: z.muted),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            fact(s['payPartnerPayable'], formatTenge(st.partnerPayableTenge)),
            fact(s['payPlatform'], formatTenge(st.platformCommissionTenge)),
            if (st.entries.isNotEmpty) ...[
              const SizedBox(height: ZSpace.sm),
              Text(s['payEntries'], style: t.titleSmall),
              const SizedBox(height: ZSpace.xs),
              for (final e in st.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          e.createdAt == null ? kindLabel(e.kind) : '${kindLabel(e.kind)} · ${formatWhen(s.lang, e.createdAt!)}',
                          style: t.bodyMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Flexible(
                        fit: FlexFit.tight,
                        child: Text(
                          formatTenge(e.amountTenge),
                          style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        );
      },
    ),
  );
  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(ZSpace.sm, ZSpace.xs, ZSpace.md, 0),
                child: Row(
                  children: [
                    IconButton(
                      key: const Key('fin-details-back'),
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    Expanded(child: Text(s['finDetails'], style: t.titleLarge)),
                  ],
                ),
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 980),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(ZSpace.md),
                      child: LayoutBuilder(
                        builder: (context, c) {
                          if (c.maxWidth < 720) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                summary,
                                const SizedBox(height: ZSpace.md),
                                order,
                                const SizedBox(height: ZSpace.md),
                                history,
                              ],
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: summary),
                                  const SizedBox(width: ZSpace.md),
                                  Expanded(child: order),
                                ],
                              ),
                              const SizedBox(height: ZSpace.md),
                              history,
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
