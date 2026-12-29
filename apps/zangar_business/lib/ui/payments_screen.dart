import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../payments/payment_models.dart';
import '../payments/payments_api.dart';
import 'biz_chrome.dart';
import 'biz_hero.dart';
import 'order_payment_section.dart';
import 'payment_settings_screen.dart';
import 'payment_widgets.dart';
import 'price_format.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';

/// Company payments. In direct mode: money received, awaiting confirmation and returned, commission 0%
/// and the history with status filters. In online mode the settlement report ([onlineBuilder]) applies.
class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key, required this.api, this.onlineBuilder});
  final PaymentsApi api;
  final WidgetBuilder? onlineBuilder;

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

const _filters = <(String?, String)>[
  (null, 'payFilterAll'),
  ('processing', 'payFilterAwaiting'),
  ('succeeded', 'payFilterReceived'),
  ('created', 'payFilterCreated'),
  ('partially_refunded', 'payFilterPartial'),
  ('refunded', 'payFilterRefunded'),
  ('cancelled', 'payFilterCancelled'),
];
const _page = 50;

class _PaymentsScreenState extends State<PaymentsScreen> with LiveReload<PaymentsScreen> {
  PaymentSettings? _settings;
  PaymentsPage? _data;
  final List<PaymentListItem> _items = [];
  String? _status;
  DateTimeRange? _period;
  bool _failed = false;
  Object? _startError;
  bool _loading = false;
  int _generation = 0;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.payment, RealtimeTopics.order};

  /// Re-reads as many rows as are shown (up to the server's page limit) without emptying the list.
  @override
  Future<void> liveReload() async {
    if (_settings == null || _loading || _data == null) return;
    final generation = ++_generation;
    final limit = _items.length.clamp(_page, 100);
    final page = await widget.api.payments(
      status: _status,
      from: _period == null ? null : _day(_period!.start),
      to: _period == null ? null : _day(_period!.end),
      limit: limit,
      offset: 0,
    );
    if (!mounted || generation != _generation) return;
    setState(() {
      _data = page;
      _items.replaceRange(0, _items.length < limit ? _items.length : limit, page.items);
      _failed = false;
    });
  }

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() => _failed = false);
    try {
      final settings = await widget.api.paymentSettings();
      if (!mounted) return;
      setState(() => _settings = settings);
      if (settings.mode != 'online' || widget.onlineBuilder == null) await _load();
    } catch (e) {
      if (mounted) {
        setState(() {
          _failed = true;
          _startError = e;
        });
      }
    }
  }

  static String _day(DateTime d) => d.toIso8601String().substring(0, 10);

  Future<void> _load({bool more = false}) async {
    final generation = ++_generation;
    setState(() {
      _failed = false;
      _loading = true;
      if (!more) {
        _data = null;
        _items.clear();
      }
    });
    try {
      final page = await widget.api.payments(
        status: _status,
        from: _period == null ? null : _day(_period!.start),
        to: _period == null ? null : _day(_period!.end),
        limit: _page,
        offset: more ? _items.length : 0,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _data = page;
        _items.addAll(page.items);
        _loading = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  Future<void> _choosePeriod() async {
    final s = Strings.of(context);
    final next = await showDateRangePicker(context: context, initialDateRange: _period, firstDate: DateTime(2020), lastDate: DateTime.now());
    if (next == null || !mounted) return;
    if (next.duration.inDays > 365) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['payPeriodTooLong'])));
      return;
    }
    _period = next;
    await _load();
  }

  Future<void> _open(PaymentListItem item) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PaymentOrderScreen(
          api: widget.api,
          orderId: item.payment.orderId,
          orderNumber: item.payment.orderNumber ?? '',
          serviceTitle: item.serviceTitle,
        ),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final settings = _settings;
    if (settings != null && settings.mode == 'online' && widget.onlineBuilder != null) return widget.onlineBuilder!(context);
    return Scaffold(
      appBar: BizAppBar(
        title: Text(s['payHubTitle']),
        actions: [
          if (settings != null)
            IconButton(
              key: const Key('pay-settings-open'),
              tooltip: s['paySettingsTitle'],
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PaymentSettingsScreen(api: widget.api))),
            ),
        ],
      ),
      body: settings == null
          ? _failed
                ? ZErrorState(key: const Key('pay-hub-failed'), title: s['payLoadFailed'], message: payLoadErrorBody(s, _startError), retryLabel: s['retry'], onRetry: _start)
                : ListView(padding: const EdgeInsets.all(ZSpace.md), children: const [ZSkeleton(height: 120)])
          : RefreshIndicator(onRefresh: _load, child: _body(s)),
    );
  }

  Widget _body(Strings s) {
    final t = Theme.of(context).textTheme;
    final data = _data;
    final localizations = MaterialLocalizations.of(context);
    final period = _period;
    return ListView(
      key: const Key('pay-hub'),
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.xl),
      children: [
        if (data != null) ...[
          BizHero(key: const Key('pay-received'), gradient: moneyHeroGradient, children: [
            Text(s['payReceived'], style: TextStyle(color: Colors.white.withValues(alpha: .75))),
            Text(formatPrice(data.receivedTenge), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: ZSpace.md),
        ],
        PayCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PayRow(s['payCommission'], s['payCommissionZero'], strong: true),
              PayNote(s['payDirectNote']),
              PayNote(s['payReceipt'], icon: Icons.receipt_long_outlined),
            ],
          ),
        ),
        const SizedBox(height: ZSpace.md),
        OutlinedButton.icon(
          key: const Key('pay-period'),
          icon: const Icon(Icons.date_range),
          onPressed: _choosePeriod,
          label: Text(
            period == null ? s['payPeriodAll'] : '${localizations.formatShortDate(period.start)} – ${localizations.formatShortDate(period.end)}',
            textAlign: TextAlign.center,
          ),
        ),
        if (period != null)
          TextButton(
            key: const Key('pay-period-clear'),
            onPressed: () {
              _period = null;
              _load();
            },
            child: Text(s['payPeriodAll']),
          ),
        const SizedBox(height: ZSpace.md),
        if (data != null) ...[_tiles(s, data), const SizedBox(height: ZSpace.md)],
        // Ref 16: one scrollable row of filters.
        SingleChildScrollView(
          key: const Key('pay-filters'),
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (status, label) in _filters)
                Padding(
                  padding: const EdgeInsets.only(right: ZSpace.sm),
                  child: ChoiceChip(
                    key: Key('pay-filter-${status ?? 'all'}'),
                    label: Text(s[label]),
                    selected: _status == status,
                    onSelected: (_) {
                      _status = status;
                      _load();
                    },
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: ZSpace.md),
        if (_failed) ...[
          Text(s['payLoadFailed'], key: const Key('pay-list-failed'), textAlign: TextAlign.center, style: t.bodyMedium),
          TextButton(onPressed: _load, child: Text(s['retry'])),
        ] else if (_loading && _items.isEmpty)
          const ZSkeleton(height: 96)
        else if (_items.isEmpty)
          ZEmptyState(key: const Key('pay-empty'), title: s['payEmpty'], message: s['payEmptyBody'])
        else ...[
          for (final item in _items) Padding(padding: const EdgeInsets.only(bottom: 10), child: _row(s, item)),
          if (data != null && _items.length < data.total)
            TextButton(key: const Key('pay-more'), onPressed: _loading ? null : () => _load(more: true), child: Text(s['payMore'])),
        ],
      ],
    );
  }

  /// Awaiting and returned tiles (received is the hero); stacked when the width or text size leaves no room for a row.
  Widget _tiles(Strings s, PaymentsPage data) {
    final z = ZangarColors.of(context);
    final tiles = [
      _tile('pay-awaiting', Icons.schedule, '${data.awaitingConfirmation}', s['payAwaiting'], z.pending),
      _tile('pay-returned', Icons.undo, formatPrice(data.returnedTenge), s['payReturnedTotal'], ZStatusColors(fg: payAccent(context), bg: payTint(context))),
    ];
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 340
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final tile in tiles) Padding(padding: const EdgeInsets.only(bottom: ZSpace.sm), child: tile)],
            )
          : IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < tiles.length; i++) ...[if (i > 0) const SizedBox(width: ZSpace.sm), Expanded(child: tiles[i])],
                ],
              ),
            ),
    );
  }

  Widget _tile(String key, IconData icon, String value, String label, ZStatusColors colors) {
    final t = Theme.of(context).textTheme;
    return Container(
      key: Key(key),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: colors.bg, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: colors.fg),
          const SizedBox(height: ZSpace.sm),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
          Text(label, style: t.bodySmall),
        ],
      ),
    );
  }

  Widget _row(Strings s, PaymentListItem item) {
    final t = Theme.of(context).textTheme;
    final p = item.payment;
    final at = p.confirmedAt ?? p.claimedAt ?? p.createdAt;
    final openReturns = item.returns.where((r) => r.state == 'requested' || r.state == 'sent' || r.state == 'rejected');
    return PayCard(
      key: Key('pay-item-${p.id}'),
      onTap: () => _open(item),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PayRow(p.orderNumber == null || p.orderNumber!.isEmpty ? item.serviceTitle : '№${p.orderNumber}', formatPrice(p.amountTenge), strong: true),
          if (p.orderNumber != null && p.orderNumber!.isNotEmpty) Text(item.serviceTitle, style: t.bodyMedium),
          Text([payMethodLabel(s, p.method), if (at != null) payMoment(s, at)].join(' · '), style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
          const SizedBox(height: ZSpace.sm),
          Wrap(
            spacing: ZSpace.sm,
            runSpacing: ZSpace.xs,
            children: [
              PayPill(status: p.status, label: payStatusLabel(s, p.status)),
              for (final r in openReturns) PayPill(status: r.state, label: payReturnStateLabel(s, r.state)),
            ],
          ),
        ],
      ),
    );
  }
}

/// The payment of one order opened from the history.
class PaymentOrderScreen extends StatelessWidget {
  const PaymentOrderScreen({super.key, required this.api, required this.orderId, required this.orderNumber, required this.serviceTitle});
  final PaymentsApi api;
  final String orderId;
  final String orderNumber;
  final String serviceTitle;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: BizAppBar(title: Text(orderNumber.isEmpty ? Strings.of(context)['payTitle'] : '№$orderNumber')),
    body: ListView(
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        if (serviceTitle.isNotEmpty) ...[
          Text(serviceTitle, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: ZSpace.md),
        ],
        OrderPaymentSection(api: api, orderId: orderId, orderNumber: orderNumber),
      ],
    ),
  );
}
