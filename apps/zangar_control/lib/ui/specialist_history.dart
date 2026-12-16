import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import 'orders_screen.dart';
import 'strings.dart';

class SpecialistHistory extends StatefulWidget {
  const SpecialistHistory({super.key, required this.specialist, required this.api, required this.onBack});
  final GlobalSpecialist specialist;
  final ControlOrdersApi api;
  final VoidCallback onBack;

  @override
  State<SpecialistHistory> createState() => _SpecialistHistoryState();
}

class _SpecialistHistoryState extends State<SpecialistHistory> {
  static const _size = 8;
  int _page = 0;
  String _query = '';
  bool _completed = true;
  late Future<List<ControlOrder>> _orders = _fetch();

  Future<List<ControlOrder>> _fetch() async {
    final id = widget.specialist.id;
    final completed = _completed;
    final rows = await widget.api.list(specialistId: id, status: completed ? 'completed' : null);
    return rows.where((o) => o.specialistId == id && (!completed || o.status == 'completed')).toList();
  }

  void _refresh(bool completed) {
    setState(() {
      _completed = completed;
      _page = 0;
      _orders = _fetch();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final g = widget.specialist;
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
                Expanded(child: Text(s['spOrdersHistory'], style: theme.textTheme.titleLarge)),
                IconButton(
                  onPressed: () => _refresh(_completed),
                  tooltip: MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: ZSpace.md),
            ZCard(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                title: Text(g.name),
                subtitle: Text([g.partnerName, ?g.phone].join(' · ')),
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
                          ),
                          onChanged: (v) => setState(() {
                            _query = v.trim().toLowerCase();
                            _page = 0;
                          }),
                        ),
                      ),
                      for (final completed in [true, false])
                        ChoiceChip(
                          key: Key('history-completed-$completed'),
                          label: Text(s[completed ? 'ordSegCompleted' : 'ordSegAll']),
                          selected: completed == _completed,
                          onSelected: (_) => _refresh(completed),
                        ),
                    ],
                  ),
                  const SizedBox(height: ZSpace.md),
                  FutureBuilder<List<ControlOrder>>(
                    future: _orders,
                    builder: (context, result) {
                      if (result.connectionState != ConnectionState.done) return const ZSkeleton(height: 100);
                      if (result.hasError) {
                        return Column(
                          children: [
                            Text(s['ordersFailed']),
                            TextButton(onPressed: () => _refresh(_completed), child: Text(s['retry'])),
                          ],
                        );
                      }
                      final all = result.requireData;
                      final rows = all
                          .where(
                            (o) => '${o.orderNumber} ${o.serviceTitle} ${o.address} ${o.specialistName ?? ''}'
                                .toLowerCase()
                                .contains(_query),
                          )
                          .toList();
                      final offset = _page * _size;
                      final page = rows.skip(offset).take(_size).toList();
                      final l = MaterialLocalizations.of(context);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (all.length >= 200) Text(s['historyLimited']),
                          if (rows.isEmpty)
                            Text(s['ordersEmptyTitle'])
                          else ...[
                            LayoutBuilder(
                              builder: (context, constraints) {
                                if (constraints.maxWidth < 940 || MediaQuery.textScalerOf(context).scale(14) > 19) {
                                  return Column(
                                    children: [
                                      for (final o in page)
                                        ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          onTap: () => _open(o),
                                          title: Text(
                                            [if (o.orderNumber.isNotEmpty) o.orderNumber, o.serviceTitle].join(' · '),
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
                                          DataCell(Text(o.orderNumber.isEmpty ? '—' : o.orderNumber)),
                                          DataCell(
                                            Text(
                                              '${l.formatShortDate(o.slot)} ${l.formatTimeOfDay(TimeOfDay.fromDateTime(o.slot))}',
                                            ),
                                          ),
                                          DataCell(
                                            SizedBox(
                                              width: constraints.maxWidth * .24,
                                              child: Text(o.serviceTitle, maxLines: 2, overflow: TextOverflow.ellipsis),
                                            ),
                                          ),
                                          DataCell(
                                            ZStatusBadge(
                                              kind: orderStatusKind(o.status),
                                              label: orderStatusLabel(s, o.status),
                                            ),
                                          ),
                                          DataCell(
                                            IconButton(
                                              tooltip: s['orderDetails'],
                                              onPressed: () => _open(o),
                                              icon: const Icon(Icons.visibility_outlined),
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
                                Text(l.pageRowsInfoTitle(offset + 1, offset + page.length, rows.length, false)),
                                IconButton(
                                  tooltip: l.previousPageTooltip,
                                  onPressed: _page > 0 ? () => setState(() => _page--) : null,
                                  icon: const Icon(Icons.chevron_left),
                                ),
                                IconButton(
                                  tooltip: l.nextPageTooltip,
                                  onPressed: offset + page.length < rows.length ? () => setState(() => _page++) : null,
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
      MaterialPageRoute<void>(
        builder: (_) => OrderDetailScreen(order: order, api: widget.api),
      ),
    );
  }
}
