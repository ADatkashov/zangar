import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../marketing/marketing_api.dart';
import 'biz_chrome.dart';
import 'biz_kit.dart';
import 'marketing_widgets.dart';
import 'price_format.dart';
import 'strings.dart';

String _value(PromoCode p) => p.kind == 'percent' ? '−${p.value} %' : '−${formatPrice(p.value)}';

String _date(BuildContext context, DateTime d) => MaterialLocalizations.of(context).formatShortDate(d);

/// What the server's flags and period say about the code now.
Widget _state(BuildContext context, Strings s, PromoCode p) {
  final z = ZangarColors.of(context);
  final now = CityTime.now();
  final (key, colors) = !p.active
      ? ('mktInactive', z.neutral)
      : now.isAfter(p.endsAt)
      ? ('mktEnded', z.neutral)
      : now.isBefore(p.startsAt)
      ? ('mktScheduled', z.pending)
      : ('mktActive', z.success);
  return BizChip(s[key], colors);
}

String _failure(Strings s, Object error) {
  if (error is! MarketingException) return s['mktNoConnection'];
  return switch (error.code) {
    'feature_disabled' => s['mktOff'],
    'insufficient_role' => s['mktForbidden'],
    _ => s['mktFailed'],
  };
}

class PromoList extends StatelessWidget {
  const PromoList({super.key, required this.api});
  final MarketingApi api;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return MarketingLoad<List<PromoCode>>(
      load: api.promos,
      builder: (context, codes, reload) {
        Future<void> open(Widget screen) async {
          await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
          await reload();
        }

        return ListView(
          key: const Key('mkt-promos'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.xl),
          children: [
            BizNote(s['mktNotApplied'], warning: true),
            const SizedBox(height: ZSpace.sm),
            Text(s['mktFunded'], style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
            const SizedBox(height: ZSpace.md),
            if (codes.isEmpty) ZEmptyState(key: const Key('mkt-empty'), title: s['mktNoCodes']),
            for (final p in codes)
              Padding(
                padding: const EdgeInsets.only(bottom: ZSpace.sm),
                child: _PromoCard(key: Key('mkt-code-${p.id}'), promo: p, onTap: () => open(PromoDetailScreen(api: api, promo: p))),
              ),
          ],
        );
      },
    );
  }
}

/// The status wraps under the code at large text instead of squeezing it.
class _PromoCard extends StatelessWidget {
  const _PromoCard({super.key, required this.promo, required this.onTap});
  final PromoCode promo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final muted = t.bodySmall?.copyWith(color: ZangarColors.of(context).muted);
    return BizCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: ZSpace.sm,
                runSpacing: ZSpace.xs,
                children: [
                  Text('${promo.code}  ${_value(promo)}', style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  _state(context, s, promo),
                ],
              ),
              const SizedBox(height: ZSpace.xs),
              Text('${_date(context, promo.startsAt)} – ${_date(context, promo.endsAt)}', style: muted),
              Text('${s['mktUses']}: ${promo.redemptions}', style: muted),
            ],
          ),
        ),
      ),
    );
  }
}

class PromoDetailScreen extends StatefulWidget {
  const PromoDetailScreen({super.key, required this.api, required this.promo});
  final MarketingApi api;
  final PromoCode promo;

  @override
  State<PromoDetailScreen> createState() => _PromoDetailScreenState();
}

class _PromoDetailScreenState extends State<PromoDetailScreen> {
  late PromoCode _promo = widget.promo;
  bool _busy = false;

  Future<void> _deactivate() async {
    final s = Strings.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        content: Text(s['mktDeactivateAsk']),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(s['mktKeep'])),
          TextButton(key: const Key('mkt-deactivate-yes'), onPressed: () => Navigator.of(context).pop(true), child: Text(s['mktDeactivate'])),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final next = await widget.api.deactivate(_promo.id);
      if (mounted) setState(() => _promo = next);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_failure(s, e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final p = _promo;
    final canWrite = PartnerAccessScope.of(context).canWriteOffers;
    String money(int? v) => v == null ? '—' : formatPrice(v);
    return Scaffold(
      appBar: BizAppBar(title: Text(p.code)),
      body: MarketingLoad<List<PromoRedemption>>(
        load: () => widget.api.redemptions(p.id),
        builder: (context, history, _) => ListView(
          key: const Key('mkt-detail'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            BizNote(s['mktNotApplied'], warning: true),
            const SizedBox(height: ZSpace.md),
            BizCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: ZSpace.sm,
                    children: [
                      Text(_value(p), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      _state(context, s, p),
                    ],
                  ),
                  MarketingFact(
                    s['mktFor'],
                    s[switch (p.audienceRule) {
                      'first_order' => 'mktFirst',
                      'repeat_order' => 'mktAgain',
                      _ => 'mktAny',
                    }],
                  ),
                  MarketingFact(s['mktStart'], _date(context, p.startsAt)),
                  MarketingFact(s['mktEnd'], _date(context, p.endsAt)),
                  MarketingFact(s['mktMinOrder'], formatPrice(p.minOrder)),
                  if (p.kind == 'percent') MarketingFact(s['mktMaxDiscount'], money(p.maxDiscount)),
                  MarketingFact(s['mktTotalLimit'], p.totalLimit == null ? '—' : '${p.totalLimit}'),
                  MarketingFact(s['mktPerUser'], '${p.perUserLimit}'),
                  MarketingFact(s['mktBudget'], money(p.budget)),
                  MarketingFact(s['mktUses'], '${p.redemptions}'),
                  MarketingFact(s['mktReserved'], formatPrice(p.reserved)),
                  MarketingFact(s['mktSpent'], formatPrice(p.spent)),
                ],
              ),
            ),
            SectionTitle(s['mktHistory']),
            const SizedBox(height: ZSpace.sm),
            if (history.isEmpty)
              BizCard(child: Text(s['mktNoHistory'], key: const Key('mkt-no-history')))
            else
              BizRows(
                children: [
                  for (final r in history)
                    BizRow(
                      title: '${s['mktOrderAmount']} ${formatPrice(r.orderAmount)} · ${s['mktDiscount']} ${formatPrice(r.discount)}',
                      subtitle:
                          '${_date(context, r.createdAt)} · ${s[switch (r.status) {
                            'redeemed' => 'mktStateRedeemed',
                            'released' => 'mktStateReleased',
                            'reversed' => 'mktStateReversed',
                            _ => 'mktStateReserved',
                          }]}',
                    ),
                ],
              ),
            if (canWrite && p.active) ...[
              const SizedBox(height: ZSpace.lg),
              OutlinedButton(key: const Key('mkt-deactivate'), onPressed: _busy ? null : _deactivate, child: Text(s['mktDeactivate'])),
            ],
          ],
        ),
      ),
    );
  }
}
