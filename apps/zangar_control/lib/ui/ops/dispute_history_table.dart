import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../disputes/dispute_cases_api.dart';
import '../dispute_cards.dart';
import '../dispute_presentation.dart';
import '../localization/dispute_v31_loc.dart';
import '../strings.dart';
import 'dispute_rows.dart';

/// The closed disputes as a table (Figma 127:249290). The row has no resolver, decision, refund or client.
class DisputeHistoryTable extends StatelessWidget {
  const DisputeHistoryTable({super.key, required this.rows, required this.status, required this.onOpen});
  final List<DisputeCaseRow> rows;

  /// The status filter; null lists every status and adds its column.
  final String? status;
  final ValueChanged<DisputeCaseRow> onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final open = status == 'open';
    final flex = [26, 14, 30, 12, if (status == null) 16, 14];
    Widget line(List<Widget> cells, {double vertical = 8}) => Padding(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: vertical),
      child: Row(
        children: [
          for (final (i, c) in cells.indexed)
            Expanded(
              flex: flex[i],
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Align(alignment: Alignment.centerLeft, child: c),
              ),
            ),
        ],
      ),
    );
    final head = ZV31Text.captionStrong.copyWith(color: z.inkMuted);
    final body = ZV31Text.body.copyWith(color: z.ink);
    return Column(
      key: const Key('disputes-table'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(
          color: z.surfaceAlt,
          child: line(vertical: 10, [
            Text(dv(context, 'orderCompany'), style: head),
            Text(dv(context, 'reason'), style: head),
            Text(dv(context, 'description'), style: head),
            Text(dv(context, 'amount'), style: head),
            if (status == null) Text(dv(context, 'status'), style: head),
            Text(open || status == null ? s['dspThCreated'] : dv(context, 'closed'), style: head),
          ]),
        ),
        for (final r in rows) ...[
          const Divider(),
          InkWell(
            key: Key('dispute-${r.id}'),
            onTap: () => onOpen(r),
            child: line([
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ['№${r.orderNumber}', r.serviceTitle].where((x) => x.length > 1).join(' · '),
                    style: ZV31Text.bodyStrong.copyWith(color: z.ink),
                  ),
                  Text(
                    [r.partnerName, ?r.specialistName].where((x) => x.isNotEmpty).join(' · '),
                    style: ZV31Text.caption.copyWith(color: z.inkMuted),
                  ),
                ],
              ),
              Text(reasonLabel(s, r.reason), style: body),
              Text(r.descriptionPreview, maxLines: 2, overflow: TextOverflow.ellipsis, style: body),
              Text(disputePrice(s, disputeFromRow(r)), style: body),
              if (status == null) DisputeStatusTag(dispute: disputeFromRow(r)),
              Text(
                formatWhen(s.lang, ((open || status == null) ? r.createdAt : r.resolvedAt ?? r.createdAt).toLocal()),
                style: body,
              ),
            ]),
          ),
        ],
      ],
    );
  }
}
