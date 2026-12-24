import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart';
import 'dispute_presentation.dart';
import 'strings.dart';
import 'table/table_kit.dart';

/// Desktop table of the disputes list (ref 181). Columns without backend data (client, due date) are absent by design.
class DisputeTable extends StatelessWidget {
  const DisputeTable({super.key, required this.items, required this.onOpen, this.embedded = false});

  /// Inside a scrolling server-paged page: no own scrolling and no «shown N» footer (the pager states the range).
  final bool embedded;
  final List<Dispute> items;
  final void Function(Dispute) onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final priced = items.any((d) => d.priceFrom != null); // queue rows of the case backend carry no amount
    Widget text(String v, {Color? color, bool strong = false, String? sub}) =>
        CellText(v, color: color, strong: strong, sub: sub);
    final table = ZTable(
      bordered: false,
      columns: [
        ZColumn(s['dspThNumber'], 12),
        ZColumn(s['dspThOrder'], 22),
        ZColumn(s['dspThCompany'], 26),
        ZColumn(s['dspThType'], 18),
        ZColumn(s['dspThCreated'], 18),
        if (priced) ZColumn(s['dspThSum'], 14),
        ZColumn(s['tableStatus'], 16),
        const ZColumn('', 6),
      ],
      rows: [
        for (final d in items)
          ZRow(
            key: Key('dispute-${d.id}'),
            onTap: () => onOpen(d),
            cells: [
              text(d.id.length > 8 ? d.id.substring(0, 8) : d.id, color: colors.muted),
              text(
                d.orderNumber.isEmpty ? d.bookingId : d.orderNumber,
                sub: d.serviceTitle.isEmpty ? null : d.serviceTitle,
                strong: true,
                color: colors.primary,
              ),
              text(
                d.partnerName.isEmpty ? '—' : d.partnerName,
                sub: (d.specialistName ?? '').isEmpty ? null : d.specialistName,
              ),
              text(reasonLabel(s, d.reason)),
              text(formatWhen(s.lang, d.createdAt)),
              if (priced) text(disputePrice(s, d), strong: true),
              ZStatusBadge(kind: disputeBadge(s, d).$1, label: disputeBadge(s, d).$2),
              RowMenu(id: 'dispute-menu-${d.id}', onOpen: () => onOpen(d)),
            ],
          ),
      ],
    );
    return ListView(
      key: const Key('disputes-table'),
      shrinkWrap: embedded,
      physics: embedded ? const NeverScrollableScrollPhysics() : null,
      padding: embedded ? EdgeInsets.zero : const EdgeInsets.all(ZSpace.md),
      children: [
        table,
        const Divider(height: 1),
        if (!embedded) Padding(
          padding: const EdgeInsets.only(top: ZSpace.sm),
          child: Text(
            '${s['ordersShown']}: ${items.length}',
            key: const Key('disputes-shown'),
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}
