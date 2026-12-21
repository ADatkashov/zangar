import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import 'strings.dart';


import 'finance_display.dart';
import 'partner_accrual.dart';

class FinancePayouts extends StatelessWidget {
  const FinancePayouts({
    super.key,
    required this.api,
    required this.future,
    required this.search,
    required this.query,
    required this.onQuery,
    required this.onRetry,
  });
  final ControlOrdersApi api;
  final Future<List<ControlPayout>> future;
  final TextEditingController search;
  final String query;
  final ValueChanged<String> onQuery;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    return FutureBuilder<List<ControlPayout>>(
      key: const Key('fin-payouts-future'),
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return ListView(
            padding: const EdgeInsets.all(ZSpace.md),
            children: const [
              Padding(
                padding: EdgeInsets.only(bottom: ZSpace.md),
                child: ZSkeleton(key: Key('fin-payouts-loading'), height: 64),
              ),
            ],
          );
        }
        if (snapshot.hasError) {
          return ZStateView(
            key: const Key('fin-payouts-failed'),
            icon: Icons.cloud_off_outlined,
            title: s['dirFailed'],
            actionLabel: s['retry'],
            onAction: onRetry,
          );
        }
        final q = query.trim().toLowerCase();
        final all = snapshot.data ?? const <ControlPayout>[];
        final visible = [
          for (final p in all)
            if (q.isEmpty || p.partnerName.toLowerCase().contains(q)) p,
        ];
        if (all.isEmpty) {
          return ZEmptyState(key: const Key('fin-payouts-empty'), title: s['finPayoutsEmpty']);
        }
        final net = all.fold<int>(0, (a, p) => a + p.netTenge);
        final clawback = all.fold<int>(0, (a, p) => a + p.clawbackTenge);
        return ListView(
          key: const Key('fin-payouts-scroll'),
          padding: EdgeInsets.zero,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
              child: Row(
                children: [
                  financeKpi(
                    context,
                    'kpi-pay-partners',
                    s['bizCompanies'],
                    '${all.length}',
                    Icons.business_outlined,
                    const Color(0xFF7939E4),
                  ),
                  financeKpi(
                    context,
                    'kpi-pay-net',
                    s['finNet'],
                    financeMoney(net),
                    Icons.payments_outlined,
                    const Color(0xFF7939E4),
                  ),
                  financeKpi(
                    context,
                    'kpi-pay-clawback',
                    s['finClawback'],
                    financeMoney(clawback),
                    Icons.money_off_outlined,
                    const Color(0xFFF59E0B),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.sm),
              child: TextField(
                key: const Key('pay-search'),
                controller: search,
                onChanged: onQuery,
                decoration: InputDecoration(hintText: s['finSearchHint'], prefixIcon: const Icon(Icons.search), isDense: true),
              ),
            ),
            if (visible.isEmpty)
              SizedBox(
                height: 320,
                child: ZEmptyState(key: const Key('fin-payouts-empty'), title: s['finPayoutsEmpty']),
              )
            else
              LayoutBuilder(
                builder: (context, bounds) {
                  final wide = bounds.maxWidth >= 700 && MediaQuery.textScalerOf(context).scale(16) <= 20;
                  return wide
                      ? _payoutsTable(context, s, visible, shrinkWrap: true)
                      : _payoutsCards(context, s, visible, shrinkWrap: true);
                },
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm),
              child: Text('${s['ordersShown']}: ${visible.length}', key: const Key('fin-payouts-shown'), style: t.bodySmall),
            ),
          ],
        );
      },
    );
  }

  Widget _payoutsCards(BuildContext context, Strings s, List<ControlPayout> items, {bool shrinkWrap = false}) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView.separated(
      key: const Key('fin-payouts-list'),
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
      itemBuilder: (context, i) {
        final p = items[i];
        return ZCard(
          key: Key('payout-${p.partnerId}'),
          onTap: () => _showPayoutLegs(context, s, p),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.partnerName, style: t.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text(
                          '${s['finPayable']}: ${financeMoney(p.payableTenge)} · ${s['finClawback']}: ${financeMoney(p.clawbackTenge)}',
                          style: t.bodySmall?.copyWith(color: z.muted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Flexible(
                    child: Text(
                      financeMoney(p.netTenge),
                      style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _payoutsTable(BuildContext context, Strings s, List<ControlPayout> items, {bool shrinkWrap = false}) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    Widget head(String text, int flex) => Expanded(
      flex: flex,
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(color: colors.muted, fontWeight: FontWeight.w600),
      ),
    );
    Widget cell(String text, int flex, {FontWeight? weight}) => Expanded(
      flex: flex,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: weight),
      ),
    );
    return ListView(
      key: const Key('fin-payouts-table'),
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: ZSpace.sm),
          child: Row(
            children: [
              head(s['spThCompany'], 30),
              head(s['finPayable'], 20),
              head(s['finClawback'], 20),
              head(s['finNet'], 16),
              head(s['finLegs'], 8),
            ],
          ),
        ),
        const Divider(height: 1),
        for (final p in items)
          InkWell(
            key: Key('payout-${p.partnerId}'),
            onTap: () => _showPayoutLegs(context, s, p),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: 10),
              child: Row(
                children: [
                  cell(p.partnerName, 30, weight: FontWeight.w600),
                  cell(financeMoney(p.payableTenge), 20),
                  cell(financeMoney(p.clawbackTenge), 20),
                  cell(financeMoney(p.netTenge), 16, weight: FontWeight.w800),
                  cell('${p.legs}', 8),
                ],
              ),
            ),
          ),
        const Divider(height: 1),
      ],
    );
  }

  Future<void> _showPayoutLegs(BuildContext context, Strings s, ControlPayout p) =>
      showPartnerAccrual(context, api, p.partnerId, initial: p);
}
