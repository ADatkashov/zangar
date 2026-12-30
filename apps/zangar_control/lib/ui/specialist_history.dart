import 'dart:async';

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/control_destination.dart';
import '../orders/orders_api.dart';
import '../disputes/models.dart' show ControlApiException;
import '../partners/partners_api.dart';
import 'orders_screen.dart';
import 'strings.dart';
import '../net/server_caps.dart';
import '../realtime/live.dart';

class SpecialistHistory extends StatefulWidget {
  const SpecialistHistory({
    super.key,
    required GlobalSpecialist this.specialist,
    required this.api,
    required this.onBack,
  }) : company = null;
  const SpecialistHistory.company({
    super.key,
    required Partner this.company,
    required this.api,
    required this.onBack,
  }) : specialist = null;
  final GlobalSpecialist? specialist;
  final Partner? company;
  final ControlOrdersApi api;
  final VoidCallback onBack;

  @override
  State<SpecialistHistory> createState() => _SpecialistHistoryState();
}

class _SpecialistHistoryState extends State<SpecialistHistory> {
  static const _size = 8;
  int _page = 0;
  String _query = '';
  late bool _completed = widget.company == null;
  Timer? _timer;
  Future<({List<ControlOrder> items, bool more, bool remote})>? _orders;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<({List<ControlOrder> items, bool more, bool remote})> _fetch() async {
    final api = widget.api;
    final id = widget.company?.id ?? widget.specialist!.id;
    final completed = _completed;
    if (api is OrderHistoryApi) {
      try {
        final result = await (api as OrderHistoryApi).history(
          ownerId: id,
          company: widget.company != null,
          completed: completed,
          query: _query,
          offset: _page * _size,
          limit: _size,
        );
        return (items: result.items, more: result.more, remote: true);
      } on ControlApiException catch (e) {
        if (!e.notFound || widget.company != null) rethrow;
      }
    }
    // Only specialist rows carry the owner ID in the legacy response.
    if (widget.company != null) throw StateError('Company history unavailable');
    final orders = await api.list(
      specialistId: id,
      status: completed ? 'completed' : null,
    );
    final items = orders
        .where(
          (order) =>
              order.specialistId == id &&
              (!completed || order.status == 'completed'),
        )
        .toList();
    return (items: items, more: false, remote: false);
  }

  void _refresh(bool completed, {int page = 0}) {
    _timer?.cancel();
    setState(() {
      _completed = completed;
      _page = page;
      _orders = null;
    });
  }

  Future<void> _refreshLive() {
    final shown = _orders;
    return silently(_fetch, (page) {
      // A filter or page chosen meanwhile wins.
      if (mounted && identical(shown, _orders)) setState(() { _orders = SynchronousFuture(page); });
    });
  }

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.performance, onRefresh: _refreshLive, child: _screen(context));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final g = widget.specialist;
    final company = widget.company;
    final theme = Theme.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) widget.onBack();
      },
      child: Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            Row(
              children: [
                BackButton(onPressed: widget.onBack),
                Expanded(
                  child: Text(
                    s['spOrdersHistory'],
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: () => _refresh(_completed),
                  tooltip: MaterialLocalizations.of(context)
                      .refreshIndicatorSemanticLabel,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: ZSpace.md),
            ZCard(
              child: ListTile(
                leading: CircleAvatar(
                  child: Icon(
                    company == null ? Icons.person_outline : Icons.business,
                  ),
                ),
                title: Text(g?.name ?? company!.tradeName ?? company!.name),
                subtitle: Text(
                  g == null
                      ? (company?.city ?? '')
                      : [g.partnerName, ?g.phone].join(' · '),
                ),
              ),
            ),
            const SizedBox(height: ZSpace.md),
            ZCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 440,
                        child: TextField(
                          key: const Key('history-search'),
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.search),
                            hintText: s['ordersSearchHint'],
                            counterText: '',
                          ),
                          maxLength: 128,
                          onChanged: (v) {
                            _timer?.cancel();
                            _query = v.trim();
                            if (widget.api is OrderHistoryApi) {
                              _timer = Timer(
                                const Duration(milliseconds: 300),
                                () => _refresh(_completed),
                              );
                            } else {
                              setState(() => _page = 0);
                            }
                          },
                        ),
                      ),
                      for (final completed in [true, false])
                        ChoiceChip(
                          key: Key('history-completed-$completed'),
                          label: Text(
                            s[completed ? 'ordSegCompleted' : 'ordSegAll'],
                          ),
                          selected: completed == _completed,
                          onSelected: (_) => _refresh(completed),
                        ),
                    ],
                  ),
                  const SizedBox(height: ZSpace.md),
                  FutureBuilder<
                    ({List<ControlOrder> items, bool more, bool remote})
                  >(
                    future: _orders ??= _fetch(),
                    builder: (context, result) {
                      if (result.connectionState != ConnectionState.done) {
                        return const ZSkeleton(height: 100);
                      }
                      if (result.hasError) {
                        return Column(
                          children: [
                            Text(s['ordersFailed']),
                            TextButton(
                              onPressed: () => _refresh(_completed),
                              child: Text(s['retry']),
                            ),
                          ],
                        );
                      }
                      final data = result.requireData;
                      final all = data.items;
                      final rows = data.remote
                          ? all
                          : all
                                .where(
                                  (o) =>
                                      '${o.orderNumber} ${o.serviceTitle} ${o.address} ${o.specialistName ?? ''}'
                                          .toLowerCase()
                                          .contains(_query.toLowerCase()),
                                )
                                .toList();
                      final offset = _page * _size;
                      final page = data.remote
                          ? rows
                          : rows.skip(offset).take(_size).toList();
                      final l = MaterialLocalizations.of(context);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (!data.remote && all.length >= ServerCaps.orders)
                            Text(s['historyLimited']),
                          if (page.isEmpty)
                            Column(
                              children: [
                                Text(s['ordersEmptyTitle']),
                                if (_page > 0)
                                  TextButton(
                                    onPressed: () => _refresh(_completed),
                                    child: Text(l.firstPageTooltip),
                                  ),
                              ],
                            )
                          else ...[
                            LayoutBuilder(
                              builder: (context, constraints) {
                                if (constraints.maxWidth < 940 ||
                                    MediaQuery.textScalerOf(context).scale(14) >
                                        19) {
                                  return Column(
                                    children: [
                                      for (final o in page)
                                        ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          onTap: () => _open(o),
                                          title: Text(
                                            [
                                              if (o.orderNumber.isNotEmpty)
                                                o.orderNumber,
                                              o.serviceTitle,
                                            ].join(' · '),
                                          ),
                                          subtitle: Text(
                                            '${l.formatShortDate(o.slot)} · ${orderStatusLabel(s, o.status)}',
                                          ),
                                        ),
                                    ],
                                  );
                                }
                                return DataTable(
                                  showCheckboxColumn: false,
                                  columnSpacing: 16,
                                  horizontalMargin: 8,
                                  columns: [
                                    for (final key in [
                                      'ordersThNumber',
                                      'ordersThTime',
                                      'ordersThService',
                                      'ordersThStatus',
                                    ])
                                      DataColumn(label: Text(s[key])),
                                    const DataColumn(label: SizedBox.shrink()),
                                  ],
                                  rows: [
                                    for (final o in page)
                                      DataRow(
                                        onSelectChanged: (_) => _open(o),
                                        cells: [
                                          DataCell(
                                            Text(
                                              o.orderNumber.isEmpty
                                                  ? '—'
                                                  : o.orderNumber,
                                            ),
                                          ),
                                          DataCell(
                                            Text(
                                              '${l.formatShortDate(o.slot)} ${l.formatTimeOfDay(TimeOfDay.fromDateTime(o.slot))}',
                                            ),
                                          ),
                                          DataCell(
                                            SizedBox(
                                              width: constraints.maxWidth * .24,
                                              child: Text(
                                                o.serviceTitle,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ),
                                          DataCell(
                                            ZStatusBadge(
                                              kind: orderStatusKind(o.status),
                                              label: orderStatusLabel(
                                                s,
                                                o.status,
                                              ),
                                            ),
                                          ),
                                          DataCell(
                                            IconButton(
                                              tooltip: s['orderDetails'],
                                              onPressed: () => _open(o),
                                              icon: const Icon(
                                                Icons.visibility_outlined,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                  ],
                                );
                              },
                            ),
                            Wrap(
                              alignment: WrapAlignment.end,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  data.remote
                                      ? '${offset + 1}–${offset + page.length}'
                                      : l.pageRowsInfoTitle(
                                          offset + 1,
                                          offset + page.length,
                                          rows.length,
                                          false,
                                        ),
                                ),
                                IconButton(
                                  tooltip: l.previousPageTooltip,
                                  key: const Key('history-prev'),
                                  onPressed: _page == 0
                                      ? null
                                      : () => data.remote
                                            ? _refresh(
                                                _completed,
                                                page: _page - 1,
                                              )
                                            : setState(() => _page--),
                                  icon: const Icon(Icons.chevron_left),
                                ),
                                IconButton(
                                  tooltip: l.nextPageTooltip,
                                  key: const Key('history-next'),
                                  onPressed:
                                      (data.remote
                                          ? data.more
                                          : offset + page.length < rows.length)
                                      ? () => data.remote
                                            ? _refresh(
                                                _completed,
                                                page: _page + 1,
                                              )
                                            : setState(() => _page++)
                                      : null,
                                  icon: const Icon(Icons.chevron_right),
                                ),
                              ],
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _open(ControlOrder order) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(settings: ControlDestination.orderRoute(order.id), builder: (_) => OrderDetailScreen(order: order, api: widget.api)),
    );
  }
}
