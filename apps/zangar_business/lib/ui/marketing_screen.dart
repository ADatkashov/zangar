import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../marketing/marketing_api.dart';
import 'biz_chrome.dart';
import 'biz_kit.dart';
import 'marketing_promo_screens.dart';
import 'price_format.dart';
import 'strings.dart';

/// The company's marketing: its own figures and its own promo codes, as far as the member's role reaches.
/// No owner reference exists for this section.
class MarketingScreen extends StatefulWidget {
  const MarketingScreen({super.key, required this.api});
  final MarketingApi api;

  @override
  State<MarketingScreen> createState() => _MarketingScreenState();
}

class _MarketingScreenState extends State<MarketingScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final permissions = PartnerAccessScope.of(context);
    final figures = permissions.canReadAllBookings, codes = permissions.canSeeFinance;
    final showCodes = codes && (!figures || _tab == 1);
    return Scaffold(
      appBar: BizAppBar(title: Text(s['mktTitle'])),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (figures && codes)
            Padding(
              padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
              child: BizSegments(
                labels: [s['mktStats'], s['mktPromos']],
                keys: const [Key('mkt-tab-stats'), Key('mkt-tab-promos')],
                selected: _tab,
                onSelected: (i) => setState(() => _tab = i),
              ),
            ),
          Expanded(child: showCodes ? PromoList(api: widget.api) : _Figures(api: widget.api)),
        ],
      ),
    );
  }
}

/// Loading, offline and error around one request; pull to refresh reloads it.
class MarketingLoad<T> extends StatefulWidget {
  const MarketingLoad({super.key, required this.load, required this.builder});
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;

  @override
  State<MarketingLoad<T>> createState() => _MarketingLoadState<T>();
}

class _MarketingLoadState<T> extends State<MarketingLoad<T>> {
  late Future<T> _future = widget.load();

  Future<void> _reload() async {
    final next = widget.load();
    setState(() {
      _future = next;
    });
    try {
      await next;
    } catch (_) {
      // The builder below shows the failure.
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<T>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return ListView(
            key: const Key('mkt-loading'),
            padding: const EdgeInsets.all(ZSpace.md),
            children: const [ZSkeleton(height: 110), SizedBox(height: ZSpace.md), ZSkeleton(height: 110)],
          );
        }
        final error = snapshot.error;
        if (error == null) {
          return RefreshIndicator(onRefresh: _reload, child: widget.builder(context, snapshot.data as T, _reload));
        }
        if (error is! MarketingException) {
          return ZOfflineState(
            key: const Key('mkt-offline'),
            title: s['offlineTitle'],
            message: s['offlineBody'],
            retryLabel: s['retry'],
            onRetry: _reload,
          );
        }
        if (error.code == 'feature_disabled') {
          return ZStateView(key: const Key('mkt-off'), icon: Icons.local_offer_outlined, title: s['mktOff'], message: s['mktOffBody']);
        }
        return ZErrorState(
          key: const Key('mkt-failed'),
          title: s['mktLoadFailed'],
          message: error.status == 403 ? s['mktForbidden'] : s['loadFailedBody'],
          retryLabel: s['retry'],
          onRetry: _reload,
        );
      },
    );
  }
}

/// Label and value on one row; wraps instead of overflowing at large text.
class MarketingFact extends StatelessWidget {
  const MarketingFact(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 3, child: Text(label, style: t.bodyMedium?.copyWith(color: ZangarColors.of(context).muted))),
          const SizedBox(width: ZSpace.sm),
          Expanded(flex: 2, child: Text(value, textAlign: TextAlign.end, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }
}

class _Figures extends StatefulWidget {
  const _Figures({required this.api});
  final MarketingApi api;

  @override
  State<_Figures> createState() => _FiguresState();
}

const _periods = [7, 30, 90];

class _FiguresState extends State<_Figures> {
  int _days = 30;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
          child: BizPills(
            labels: [s['mktDays7'], s['mktDays30'], s['mktDays90']],
            selected: _periods.indexOf(_days),
            onSelected: (i) => setState(() => _days = _periods[i]),
          ),
        ),
        Expanded(
          child: MarketingLoad<MarketingStats>(
            key: ValueKey(_days),
            load: () => widget.api.stats(DateTime.now().subtract(Duration(days: _days))),
            builder: (context, stats, _) => _content(s, stats),
          ),
        ),
      ],
    );
  }

  Widget _content(Strings s, MarketingStats d) {
    String count(int? v) => v == null ? '—' : '$v';
    final rate = d.repeatRateBps;
    final money = d.money;
    Widget card(String title, List<Widget> rows, [String? note]) => Padding(
      padding: const EdgeInsets.only(top: ZSpace.sm),
      child: BizCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: ZSpace.xs),
            ...rows,
            if (note != null) ...[
              const SizedBox(height: ZSpace.xs),
              Text(note, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
            ],
          ],
        ),
      ),
    );
    return ListView(
      key: const Key('mkt-figures'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.xl),
      children: [
        card(s['mktOrders'], [
          MarketingFact(s['mktCreated'], '${d.created}'),
          MarketingFact(s['mktCompleted'], '${d.completed}'),
          MarketingFact(s['mktCancelled'], '${d.cancelled}'),
          MarketingFact(s['mktWithPromo'], '${d.withPromo}'),
        ]),
        card(s['mktCustomers'], [
          MarketingFact(s['mktCustomersTotal'], count(d.customers)),
          MarketingFact(s['mktNew'], count(d.newCustomers)),
          MarketingFact(s['mktReturning'], count(d.returningCustomers)),
          MarketingFact(s['mktRepeat'], count(d.repeatCustomers)),
          MarketingFact(s['mktRepeatRate'], rate == null ? '—' : '${(rate / 100).round()} %'),
        ], s['mktHidden'].replaceFirst('{n}', '${d.minGroupSize}')),
        if (money != null)
          card(s['mktMoney'], [
            MarketingFact(s['mktStated'], formatPrice(money.statedValue)),
            MarketingFact(s['mktCompletedValue'], formatPrice(money.completedValue)),
            MarketingFact(s['mktNoPrice'], '${money.ordersWithoutPrice}'),
            MarketingFact(s['mktPayments'], '${money.confirmedPayments}'),
            MarketingFact(s['mktPaid'], formatPrice(money.confirmedAmount)),
            MarketingFact(s['mktRefunded'], formatPrice(money.refunded)),
          ], s['mktMoneyNote']),
      ],
    );
  }
}
