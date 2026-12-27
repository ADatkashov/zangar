import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../disputes/dispute_cases_api.dart';
import '../../realtime/live.dart';
import '../../disputes/models.dart';
import '../dispute_presentation.dart';
import '../kpi_tiles.dart';
import '../localization/loc.dart';
import '../queue_parts.dart';
import '../strings.dart';
import '../table/csv_export_button.dart';
import '../table/table_kit.dart';
import 'ops_parts.dart';
import 'server_list.dart';
import '../control_palette.dart';

const _reasons = ['price', 'quality', 'no_show', 'damage', 'other'];

DisputeStatus disputeStatusOf(String wire) => switch (wire) {
  'resolved' => DisputeStatus.resolved,
  'rejected' => DisputeStatus.rejected,
  'cancelled' => DisputeStatus.cancelled,
  _ => DisputeStatus.open,
};

/// The dispute a queue row describes; the card loads the full text and payment afterwards.
Dispute disputeFromRow(DisputeCaseRow r) => Dispute(
  id: r.id,
  bookingId: r.bookingId,
  reason: r.reason,
  description: r.descriptionPreview,
  status: disputeStatusOf(r.status),
  createdAt: r.createdAt.toLocal(),
  resolvedAt: r.resolvedAt?.toLocal(),
  orderNumber: r.orderNumber,
  serviceTitle: r.serviceTitle,
  partnerName: r.partnerName,
  specialistName: r.specialistName,
  priceType: r.priceType,
  priceFrom: r.priceFrom,
  currency: r.currency,
);

/// Disputes queue and history (slots 067/071, refs 181/127): server counts, search, status, type, period, order and pages.
/// The amount is the order price. No client name, deadline or «overdue» column: the row has none.
class DisputeCasesView extends StatefulWidget {
  const DisputeCasesView({super.key, required this.api, required this.onOpen});
  final DisputeCasesApi api;
  final Future<void> Function(Dispute) onOpen;

  @override
  State<DisputeCasesView> createState() => _DisputeCasesViewState();
}

class _DisputeCasesViewState extends State<DisputeCasesView> {
  final _list = GlobalKey<ServerListState<DisputeCasePage>>();
  String? _status;
  String? _reason;
  String _q = '';
  DateTimeRange? _range;
  bool _oldest = false;

  Future<void> _open(DisputeCaseRow r) async {
    await widget.onOpen(disputeFromRow(r));
    if (mounted) {
      await _list.currentState?.reload(); // the list always reflects the server
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    return ServerList<DisputeCasePage>(
      key: _list,
      topics: LiveTopics.disputes,
      queryKey: (_status, _reason, _q, _range, _oldest),
      emptyText: s['emptyTitle'],
      fetch: (offset, limit) => widget.api.page(
        status: _status,
        reason: _reason,
        q: _q,
        from: _range?.start,
        to: _range?.end,
        oldestFirst: _oldest,
        limit: limit,
        offset: offset,
      ),
      total: (p) => p.total,
      count: (p) => p.items.length,
      header: (context, page) {
        final c = page?.counts;
        final all = c == null
            ? null
            : c.open + c.resolved + c.rejected + c.cancelled;
        String n(int? v) => v == null ? '—' : '$v';
        KpiTile kpi(
          String key,
          String label,
          int? value,
          IconData icon,
          Color tint,
        ) => KpiTile(
          key: Key(key),
          label: label,
          value: n(value),
          icon: icon,
          tint: tint,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KpiGrid(
              tiles: [
                kpi(
                  'kpi-dsp-total',
                  s['dspTotal'],
                  all,
                  Icons.inventory_2_outlined,
                  controlViolet,
                ),
                kpi(
                  'kpi-dsp-open',
                  s['dspOpen'],
                  c?.open,
                  Icons.flag_outlined,
                  controlViolet,
                ),
                kpi(
                  'kpi-dsp-resolved',
                  s['dspResolved'],
                  c?.resolved,
                  Icons.check_circle_outline,
                  controlGreen,
                ),
                kpi(
                  'kpi-dsp-rejected',
                  s['dspRejected'],
                  c?.rejected,
                  Icons.cancel_outlined,
                  ZangarColors.of(context).danger,
                ),
              ],
            ),
          ],
        );
      },
      filters: (context, page) {
        final c = page?.counts;
        String n(int? v) => v == null ? '—' : '$v';
        return FilterRow(
        search: OpsSearch(
          key: const Key('disputes-search'),
          hint: s['dspSearchHint'],
          onChanged: (v) => setState(() => _q = v),
        ),
        filters: [
          OpsPeriod(range: _range, onChanged: (v) => setState(() => _range = v)),
          FilterMenu(
            prefix: 'seg',
            label: s['tableStatus'],
            options: [
              (null, '${s['dspAllStatus']} (${n(c == null ? null : c.open + c.resolved + c.rejected + c.cancelled)})'),
              ('open', '${s['dspOpen']} (${n(c?.open)})'),
              ('resolved', '${s['dspResolved']} (${n(c?.resolved)})'),
              ('rejected', '${s['dspRejected']} (${n(c?.rejected)})'),
              ('cancelled', '${s['dspCancelled']} (${n(c?.cancelled)})'),
            ],
            selected: _status,
            onSelected: (v) => setState(() => _status = v),
          ),
          FilterMenu(
            prefix: 'disputes-reason',
            label: s['dspThType'],
            options: [
              (null, s['dspAllTypes']),
              for (final r in _reasons) (r, reasonLabel(s, r)),
            ],
            selected: _reason,
            onSelected: (v) => setState(() => _reason = v),
          ),
          ActionChip(
            key: const Key('disputes-sort'),
            avatar: const Icon(Icons.swap_vert, size: 16),
            label: Text(_oldest ? l['op.dsp.oldest'] : l['op.dsp.newest']),
            onPressed: () => setState(() => _oldest = !_oldest),
          ),
          CsvExportButton(
            key: const Key('disputes-export'),
            filename: 'zangar-control-disputes.csv',
            fetch: () => widget.api.exportCsv(status: _status, reason: _reason, q: _q, from: _range?.start, to: _range?.end),
          ),
        ],
        );
      },
      body: (context, page) => LayoutBuilder(
        builder: (context, c) =>
            c.maxWidth >= 700 &&
                MediaQuery.textScalerOf(context).scale(16) <= 20
            ? DisputeTable(
                embedded: true,
                items: [for (final r in page.items) disputeFromRow(r)],
                onOpen: (d) =>
                    _open(page.items.firstWhere((r) => r.id == d.id)),
              )
            : Column(
                children: [for (final r in page.items) _card(context, s, l, r)],
              ),
      ),
    );
  }

  Widget _card(BuildContext context, Strings s, Loc l, DisputeCaseRow r) {
    final t = Theme.of(context).textTheme;
    final muted = ZangarColors.of(context).muted;
    final (kind, label) = disputeBadge(s, disputeFromRow(r));
    final age = r.status == 'open' ? l['op.dsp.age'] : l['op.dsp.closedIn'];
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: ZCard(
        key: Key('dispute-${r.id}'),
        onTap: () => _open(r),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: ZSpace.sm,
              runSpacing: ZSpace.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '#${r.id.length > 8 ? r.id.substring(0, 8) : r.id}',
                  style: t.bodySmall?.copyWith(color: muted),
                ),
                Text(reasonLabel(s, r.reason), style: t.titleMedium),
                ZStatusBadge(kind: kind, label: label),
                if (r.priceFrom != null)
                  Text(disputePrice(s, disputeFromRow(r)), style: t.titleMedium),
              ],
            ),
            const SizedBox(height: ZSpace.xs),
            Text(
              r.descriptionPreview,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: ZSpace.xs),
            Text(
              [
                r.orderNumber,
                r.partnerName,
                ?r.specialistName,
              ].where((x) => x.isNotEmpty).join(' · '),
              style: TextStyle(color: muted),
            ),
            Text(
              '${formatWhen(s.lang, r.createdAt.toLocal())} · $age: ${r.ageHours} · ${l['op.dsp.messages']}: ${r.messages} · ${l['op.dsp.photos']}: ${r.photos}',
              style: t.bodySmall?.copyWith(color: muted),
            ),
          ],
        ),
      ),
    );
  }
}
