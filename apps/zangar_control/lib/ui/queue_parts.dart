import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart';
import 'dispute_presentation.dart';
import 'strings.dart';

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
    Widget head(String text, int flex) => Expanded(
      flex: flex,
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: colors.muted,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    Widget cell(
      String text,
      int flex, {
      FontWeight? weight,
      Color? color,
      TextAlign align = TextAlign.start,
    }) => Expanded(
      flex: flex,
      child: Text(
        text,
        textAlign: align,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: weight,
          color: color,
        ),
      ),
    );
    return ListView(
      key: const Key('disputes-table'),
      shrinkWrap: embedded,
      physics: embedded ? const NeverScrollableScrollPhysics() : null,
      padding: embedded ? EdgeInsets.zero : const EdgeInsets.all(ZSpace.md),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: ZSpace.sm,
            vertical: ZSpace.sm,
          ),
          child: Row(
            children: [
              head(s['dspThNumber'], 14),
              head(s['dspThOrder'], 16),
              head(s['dspThCompany'], 26),
              head(s['dspThType'], 20),
              head(s['dspThCreated'], 20),
              if (priced) head(s['dspThSum'], 14),
              head(s['tableStatus'], 18),
            ],
          ),
        ),
        const Divider(height: 1),
        for (final d in items)
          InkWell(
            key: Key('dispute-${d.id}'),
            onTap: () => onOpen(d),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ZSpace.sm,
                vertical: 10,
              ),
              child: Row(
                children: [
                  cell(
                    d.id.length > 8 ? d.id.substring(0, 8) : d.id,
                    14,
                    color: colors.muted,
                  ),
                  cell(
                    d.orderNumber.isEmpty ? d.bookingId : d.orderNumber,
                    16,
                    weight: FontWeight.w600,
                    color: colors.primary,
                  ),
                  Expanded(
                    flex: 26,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          d.partnerName.isEmpty ? '—' : d.partnerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium,
                        ),
                        if ((d.specialistName ?? '').isNotEmpty)
                          Text(
                            d.specialistName!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  cell(reasonLabel(s, d.reason), 20),
                  cell(formatWhen(s.lang, d.createdAt), 20),
                  if (priced) cell(disputePrice(s, d), 14, weight: FontWeight.w600),
                  Expanded(
                    flex: 18,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ZStatusBadge(
                        kind: disputeBadge(s, d).$1,
                        label: disputeBadge(s, d).$2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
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
