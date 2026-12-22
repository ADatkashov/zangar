import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import 'amount_format.dart';
import 'strings.dart';

/// Partner accrual details (slot 065): a full page with Back, as the reference shows,
/// not a dialog. Ledger legs only; no bank transfer entity exists.
Future<void> showPartnerAccrual(
  BuildContext context,
  ControlOrdersApi api,
  String id, {
  ControlPayout? initial,
}) {
  final s = Strings.of(context);
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (page) => Scaffold(
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  ZSpace.sm,
                  ZSpace.xs,
                  ZSpace.md,
                  0,
                ),
                child: Row(
                  children: [
                    IconButton(
                      key: const Key('fin-payout-back'),
                      tooltip: MaterialLocalizations.of(page).backButtonTooltip,
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => Navigator.of(page).pop(),
                    ),
                    Expanded(
                      child: Text(
                        s['finPayoutDetails'],
                        style: Theme.of(page).textTheme.titleLarge,
                      ),
                    ),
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
                      child: _Accrual(api, id, initial),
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

class _Accrual extends StatefulWidget {
  const _Accrual(this.api, this.id, this.initial);
  final ControlOrdersApi api;
  final String id;
  final ControlPayout? initial;
  @override
  State<_Accrual> createState() => _AccrualState();
}

class _AccrualState extends State<_Accrual> {
  Future<ControlPayout?>? summary;
  Future<List<PayoutLeg>>? legs;

  Widget failed(Strings s) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(s['dirFailed'], key: const Key('fin-legs-error')),
      TextButton(
        onPressed: () => setState(() {
          summary = null;
          legs = null;
        }),
        child: Text(s['retry']),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final initial = widget.initial;
    if (initial != null) return details(s, initial);
    return FutureBuilder<ControlPayout?>(
      future: summary ??= (widget.api as PartnerAccrualApi).accrual(widget.id),
      builder: (context, result) {
        if (result.connectionState != ConnectionState.done) {
          return const ZSkeleton(height: 64);
        }
        if (result.hasError) return failed(s);
        final p = result.data;
        if (p == null) return Text(s['finPayoutsEmpty']);
        if (p.partnerId != widget.id) return failed(s);
        return details(s, p);
      },
    );
  }

  Widget details(Strings s, ControlPayout p) {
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
      'partner_clawback' => s['payKindClawback'],
      _ => kind,
    };
    final summaryCard = ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(
            Icons.account_balance_outlined,
            color: Theme.of(context).colorScheme.primary,
          ),
          Text(p.partnerName, style: t.titleMedium),
          Text(formatTenge(p.netTenge), style: t.headlineSmall),
          Text(s['finLedgerNotice'], style: t.bodySmall),
        ],
      ),
    );
    final breakdown = ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['finBreakdown'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          fact(s['finPayable'], formatTenge(p.payableTenge)),
          fact(s['finClawback'], formatTenge(p.clawbackTenge)),
          const Divider(),
          fact(s['finNet'], formatTenge(p.netTenge)),
        ],
      ),
    );
    final wide =
        MediaQuery.sizeOf(context).width >= 720 &&
        MediaQuery.textScalerOf(context).scale(14) < 20;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: summaryCard),
              const SizedBox(width: ZSpace.md),
              Expanded(child: breakdown),
            ],
          )
        else ...[
          summaryCard,
          const SizedBox(height: ZSpace.md),
          breakdown,
        ],
        const SizedBox(height: ZSpace.md),
        ZCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${s['finLegs']} (${p.legs})', style: t.titleMedium),
              const Divider(),
              FutureBuilder<List<PayoutLeg>>(
                key: Key('fin-legs-${p.partnerId}'),
                future: legs ??= widget.api.payoutLegs(p.partnerId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const ZSkeleton(height: 64);
                  }
                  final l = MaterialLocalizations.of(context);
                  final entries = snapshot.data;
                  if (snapshot.hasError || entries == null) {
                    return failed(s);
                  }
                  if (entries.isEmpty) {
                    return Text(
                      s['finPayoutsEmpty'],
                      key: const Key('fin-legs-empty'),
                      style: t.bodyMedium?.copyWith(color: z.muted),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (entries.length < p.legs)
                        Text(
                          l.pageRowsInfoTitle(1, entries.length, p.legs, false),
                        ),
                      for (final leg in entries)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  leg.orderNumber.isEmpty
                                      ? kindLabel(leg.kind)
                                      : '${kindLabel(leg.kind)} · ${leg.orderNumber}',
                                  style: t.bodyMedium,
                                ),
                              ),
                              if (wide && leg.createdAt != null)
                                Expanded(
                                  child: Text(
                                    l.formatShortDate(leg.createdAt!.toLocal()),
                                    style: t.bodyMedium,
                                  ),
                                ),
                              Flexible(
                                child: Text(
                                  formatTenge(leg.amountTenge),
                                  style: t.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                  textAlign: TextAlign.end,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
