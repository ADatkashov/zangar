import 'dart:async';

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../disputes/models.dart' show ControlApiException;
import '../net/server_caps.dart';
import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../realtime/live.dart';
import '../shell/control_destination.dart';
import 'localization/people_loc.dart';
import 'order_detail_screen.dart';
import 'order_presentation.dart' show orderPrice, orderStatusLabel;
import 'people_table.dart';
import 'people_v31.dart';
import 'review_pager.dart';
import 'strings.dart';

/// «Order history» of a specialist profile (frame 127:249188): search over one table of every order.
class SpecialistHistory extends StatefulWidget {
  const SpecialistHistory({super.key, required this.specialist, required this.api});
  final GlobalSpecialist specialist;
  final ControlOrdersApi api;

  @override
  State<SpecialistHistory> createState() => _SpecialistHistoryState();
}

class _SpecialistHistoryState extends State<SpecialistHistory> {
  static const _size = 8;
  final _search = TextEditingController();
  int _page = 0;
  String _query = '';
  Timer? _timer;
  Future<({List<ControlOrder> items, bool more, bool remote})>? _orders;

  @override
  void dispose() {
    _timer?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<({List<ControlOrder> items, bool more, bool remote})> _fetch() async {
    final api = widget.api;
    final id = widget.specialist.id;
    if (api is OrderHistoryApi) {
      try {
        final result = await (api as OrderHistoryApi).history(
          ownerId: id,
          company: false,
          completed: false,
          query: _query,
          offset: _page * _size,
          limit: _size,
        );
        return (items: result.items, more: result.more, remote: true);
      } on ControlApiException catch (e) {
        if (!e.notFound) rethrow;
      }
    }
    // Only specialist rows carry the owner ID in the legacy response.
    final orders = await api.list(specialistId: id);
    final items = orders.where((order) => order.specialistId == id).toList();
    return (items: items, more: false, remote: false);
  }

  void _refresh({int page = 0}) {
    _timer?.cancel();
    setState(() {
      _page = page;
      _orders = null;
    });
  }

  Future<void> _refreshLive() {
    final shown = _orders;
    return silently(_fetch, (page) {
      // A search or page chosen meanwhile wins.
      if (mounted && identical(shown, _orders)) {
        setState(() { _orders = SynchronousFuture(page); });
      }
    });
  }

  void _onSearch(String value) {
    _timer?.cancel();
    _query = value.trim();
    if (widget.api is OrderHistoryApi) {
      _timer = Timer(const Duration(milliseconds: 300), _refresh);
    } else {
      setState(() => _page = 0);
    }
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(topics: LiveTopics.performance, onRefresh: _refreshLive, child: _body(context));

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      key: const Key('sp-history'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: KeyedSubtree(
              key: const Key('history-search'),
              child: PSearch(controller: _search, hint: PeopleStrings.of(context)['searchHistory'], maxLength: 128, onChanged: _onSearch),
            ),
          ),
        ),
        const SizedBox(height: ZSpace.md),
        FutureBuilder<({List<ControlOrder> items, bool more, bool remote})>(
          future: _orders ??= _fetch(),
          builder: (context, result) {
            if (result.connectionState != ConnectionState.done) return const ZSkeleton(height: 100);
            if (result.hasError) {
              return Column(
                children: [
                  Text(s['ordersFailed']),
                  TextButton(onPressed: _refresh, child: Text(s['retry'])),
                ],
              );
            }
            return _results(context, result.requireData);
          },
        ),
      ],
    );
  }

  Widget _results(BuildContext context, ({List<ControlOrder> items, bool more, bool remote}) data) {
    final s = Strings.of(context);
    final query = _query.toLowerCase();
    final rows = data.remote ? data.items : data.items.where((o) => '${o.orderNumber} ${o.serviceTitle} ${o.street}'.toLowerCase().contains(query)).toList();
    final offset = _page * _size;
    final page = data.remote ? rows : rows.skip(offset).take(_size).toList();
    final more = data.remote ? data.more : offset + page.length < rows.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!data.remote && data.items.length >= ServerCaps.orders) Text(s['historyLimited']),
        if (page.isEmpty) Text(s['ordersEmptyTitle']) else _table(context, page),
        if (_page > 0 || more)
          ReviewPager(
            from: page.isEmpty ? 0 : offset + 1,
            to: offset + page.length,
            canPrev: _page > 0,
            canNext: more,
            onPrev: () => data.remote ? _refresh(page: _page - 1) : setState(() => _page--),
            onNext: () => data.remote ? _refresh(page: _page + 1) : setState(() => _page++),
          ),
      ],
    );
  }

  Widget _table(BuildContext context, List<ControlOrder> orders) {
    final s = Strings.of(context);
    final p = PeopleStrings.of(context);
    return PTable(
      columns: [pFlex(p['colOrder'], 4), pFixed(p['colVisit'], 160), pFixed(p['colSum'], 120), pFixed(p['colStatus'], 180)],
      rows: [
        for (final o in orders)
          () {
            final title = Text([if (o.orderNumber.isNotEmpty) '№${o.orderNumber}', o.serviceTitle].join(' · '));
            final visit = formatWhen(s.lang, o.slot.toLocal());
            final tag = PTag(tone: _tone(o.status), label: orderStatusLabel(s, o.status));
            return (
              key: Key('history-order-${o.id}'),
              onTap: () => _open(o),
              selected: false,
              cells: <Widget>[
                PTitleCell(title: title, caption: o.street.isEmpty ? null : o.street),
                Text(visit),
                Text(orderPrice(s, o)),
                tag,
              ],
              narrow: PNarrowRow(title: title, lines: [if (o.street.isNotEmpty) o.street, '$visit · ${orderPrice(s, o)}'], trailing: tag),
            );
          }(),
      ],
    );
  }

  PTone _tone(String status) => switch (status) {
    'completed' => PTone.success,
    'declined' || 'cancelled' => PTone.neutral,
    _ => PTone.warning,
  };

  void _open(ControlOrder order) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: ControlDestination.orderRoute(order.id),
        builder: (_) => OrderDetailScreen(order: order, api: widget.api),
      ),
    );
  }
}
