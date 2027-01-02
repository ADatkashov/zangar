import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_states.dart';
import '../payments/payment_models.dart';
import '../payments/payments_api.dart';
import 'order_payment_section.dart';
import 'payment_period_sheet.dart';
import 'payment_settings_screen.dart';
import 'payment_widgets.dart';
import 'price_format.dart';
import 'strings.dart';
import 'v31_company_kit.dart';
import 'v31_work_theme.dart';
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

/// The segments over the figures; a period chosen by hand selects none of them.
enum _Range { week, month, all }

class _PaymentsScreenState extends State<PaymentsScreen> with LiveReload<PaymentsScreen> {
  PaymentSettings? _settings;
  PaymentsPage? _data;
  final List<PaymentListItem> _items = [];
  String? _status;
  _Range? _range = _Range.month;
  DateTimeRange? _period = _rangeOf(_Range.month);
  List<PaymentListItem> _awaiting = const [];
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
    final claims = await _claims();
    if (!mounted || generation != _generation) return;
    setState(() {
      _awaiting = claims;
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

  static DateTimeRange? _rangeOf(_Range range) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return switch (range) {
      _Range.week => DateTimeRange(start: today.subtract(const Duration(days: 6)), end: today),
      _Range.month => DateTimeRange(start: DateTime(now.year, now.month), end: today),
      _Range.all => null,
    };
  }

  Future<void> _setRange(_Range range) async {
    _range = range;
    _period = _rangeOf(range);
    await _load();
  }

  /// Claims to check, whatever period the figures show.
  Future<List<PaymentListItem>> _claims() async => (await widget.api.payments(status: 'processing', limit: _page)).items;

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
      final claims = more || _status != null ? null : await _claims();
      if (!mounted || generation != _generation) return;
      setState(() {
        if (claims != null) _awaiting = claims;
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
    final next = await showPaymentPeriodSheet(context, initial: _period);
    if (next == null || !mounted) return;
    _range = null;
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
    final settings = _settings;
    if (settings != null && settings.mode == 'online' && widget.onlineBuilder != null) return widget.onlineBuilder!(context);
    return V31WorkTheme(child: Builder(builder: _screen));
  }

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    return V31Page(
      title: s['payHubTitle'],
      backLabel: s['back'],
      body: _settings == null
          ? _failed
                ? payRoleRefused(_startError)
                      ? BizNoAccessState(key: const Key('pay-hub-failed'), message: s['payErr_insufficient_role'])
                      : BizErrorState(key: const Key('pay-hub-failed'), title: s['payLoadFailed'], message: payLoadErrorBody(s, _startError), retryLabel: s['retry'], onRetry: _start)
                : ListView(padding: const EdgeInsets.all(v31Gutter), children: const [ZSkeleton(height: 120)])
          : RefreshIndicator(onRefresh: _load, child: _body(context, s)),
    );
  }

  Widget _body(BuildContext context, Strings s) {
    final data = _data;
    final localizations = MaterialLocalizations.of(context);
    final period = _period;
    // With no status filter the claims to check lead the screen and are not repeated below.
    final waiting = _status == null ? _awaiting : const <PaymentListItem>[];
    final waitingIds = {for (final i in waiting) i.payment.id};
    final operations = [for (final i in _items) if (!waitingIds.contains(i.payment.id)) i];
    return ListView(
      key: const Key('pay-hub'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(v31Gutter, 8, v31Gutter, 24),
      children: [
        V31Segments(
          labels: [s['payWeek'], s['payMonth'], s['payAllTime']],
          keys: const [Key('pay-range-week'), Key('pay-range-month'), Key('pay-period-clear')],
          selected: _range?.index ?? -1,
          onSelected: (i) => _setRange(_Range.values[i]),
        ),
        const SizedBox(height: 12),
        if (data != null) ...[
          V31StatPair(
            V31Stat(key: const Key('pay-received'), label: s['payConfirmed'], value: formatPrice(data.receivedTenge), hint: s['payDirectOnly']),
            V31Stat(key: const Key('pay-returned'), label: s['payReturned'], value: formatPrice(data.returnedTenge)),
          ),
          const SizedBox(height: 12),
          V31Fact(s['payCommission'], data.commissionTenge == 0 ? '0%' : formatPrice(data.commissionTenge)),
          const SizedBox(height: 8),
          V31Note('${s['payDirectNote']}\n${s['payReceipt']}'),
        ],
        if (waiting.isNotEmpty) ...[
          KeyedSubtree(key: const Key('pay-awaiting'), child: V31Heading(s['hubAwaiting'])),
          ..._rows(context, s, waiting, awaiting: true),
        ],
        KeyedSubtree(key: const Key('pay-operations'), child: V31Heading(s['v2Operations'])),
        SingleChildScrollView(
          key: const Key('pay-filters'),
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (status, label) in _filters)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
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
        const SizedBox(height: 8),
        if (_failed) ...[
          Text(s['payLoadFailed'], key: const Key('pay-list-failed'), textAlign: TextAlign.center),
          TextButton(onPressed: _load, child: Text(s['retry'])),
        ] else if (_loading && _items.isEmpty)
          const ZSkeleton(height: 96)
        else if (_items.isEmpty && waiting.isEmpty)
          BizEmptyState(key: const Key('pay-empty'), title: s['payEmpty'], message: s['payEmptyBody'])
        else ...[
          ..._rows(context, s, operations),
          if (data != null && _items.length < data.total)
            TextButton(key: const Key('pay-more'), onPressed: _loading ? null : () => _load(more: true), child: Text(s['payMore'])),
        ],
        const SizedBox(height: 16),
        ZV31ListRow(
          key: const Key('pay-period'),
          title: s['payPeriod'],
          subtitle: period == null ? s['payPeriodAll'] : '${localizations.formatShortDate(period.start)} – ${localizations.formatShortDate(period.end)}',
          leading: const V31Tile(Icons.date_range),
          onTap: _choosePeriod,
        ),
        const Divider(),
        ZV31ListRow(
          key: const Key('pay-settings-open'),
          title: s['paySettingsTitle'],
          leading: const V31Tile(Icons.settings_outlined),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PaymentSettingsScreen(api: widget.api))),
        ),
      ],
    );
  }

  List<Widget> _rows(BuildContext context, Strings s, List<PaymentListItem> items, {bool awaiting = false}) => [
    for (final (i, item) in items.indexed) ...[if (i > 0) const Divider(), _row(context, s, item, awaiting)],
  ];

  Widget _row(BuildContext context, Strings s, PaymentListItem item, bool awaiting) {
    final p = item.payment;
    final at = p.confirmedAt ?? p.claimedAt ?? p.createdAt;
    final number = p.orderNumber ?? '';
    final name = number.isEmpty ? item.serviceTitle : '№$number';
    final openReturns = item.returns.where((r) => r.state == 'requested' || r.state == 'sent' || r.state == 'rejected');
    // With large text the amount moves under the title: the shared row keeps its trailing text on one line.
    final stacked = MediaQuery.textScalerOf(context).scale(10) > 13;
    return ZV31ListRow(
      key: Key('pay-item-${p.id}'),
      title: '${awaiting && number.isNotEmpty ? s['payOrderNumber'].replaceAll('{number}', number) : name} · ${payMethodLabel(s, p.method)}',
      subtitle: [
        if (stacked) formatPrice(p.amountTenge),
        if (!awaiting) payStatusLabel(s, p.status),
        for (final r in openReturns) payReturnStateLabel(s, r.state),
        if (at != null) awaiting ? payMoment(s, at) : MaterialLocalizations.of(context).formatShortMonthDay(at),
      ].join(' · '),
      leading: V31Tile(awaiting ? Icons.receipt_long_outlined : p.received ? Icons.check : Icons.payments_outlined),
      trailing: stacked ? null : formatPrice(p.amountTenge),
      onTap: () => _open(item),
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
  Widget build(BuildContext context) => V31WorkTheme(
    child: Builder(
      builder: (context) {
        final s = Strings.of(context);
        return V31Page(
          title: orderNumber.isEmpty ? s['payTitle'] : '№$orderNumber',
          backLabel: s['back'],
          body: ListView(
            padding: const EdgeInsets.all(v31Gutter),
            children: [
              if (serviceTitle.isNotEmpty) ...[
                Text(serviceTitle, style: ZV31Text.subtitle.copyWith(color: ZV31.of(context).ink)),
                const SizedBox(height: ZSpace.md),
              ],
              OrderPaymentSection(api: api, orderId: orderId, orderNumber: orderNumber),
            ],
          ),
        );
      },
    ),
  );
}
