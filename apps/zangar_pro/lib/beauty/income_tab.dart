import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart' show formatDay, monthLabel;
import 'kit.dart';
import 'strings.dart';
import 'v31.dart';
import 'visit_card.dart';
import 'workspaces.dart';

/// «Доход» (Figma V3.1 `127:204272`): this month's visits the salon marked paid. It is what clients paid the salon, and
/// is said so: the server has no payout rules, so no reward or commission is shown.
class BeautyIncomeTab extends StatelessWidget {
  const BeautyIncomeTab({super.key, required this.beauty});
  final BeautyWorkspace beauty;

  @override
  Widget build(BuildContext context) => BeautyV31(
    child: BeautyLoad<List<Appointment>>(
      load: beauty.api.appointments,
      changes: beauty.changes,
      builder: (context, all, _) => _body(context, all),
    ),
  );

  Widget _body(BuildContext context, List<Appointment> all) {
    final s = BeautyStrings.of(context);
    final z = ZV31.of(context);
    final now = CityTime.now();
    final paid = [
      for (final v in all.reversed)
        if (v.start.year == now.year && v.start.month == now.month && isPaid(v)) v,
    ];
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return BeautyList(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        // The frame names no period; the total is one month's, so the month is said.
        Text('${s['paidHero']} · ${monthLabel(s.lang, now)}', style: muted),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            price(s, false, paidSum(paid)),
            key: const Key('income-total'),
            style: ZV31Text.display.copyWith(color: z.ink),
          ),
        ),
        const SizedBox(height: 8),
        Text(s['notReward'], style: muted),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              header: true,
              child: Text(s['operations'], style: ZV31Text.section.copyWith(color: z.ink)),
            ),
          ),
        ),
        if (paid.isEmpty) BeautyEmptyLine(s['operationsEmpty']),
        for (final v in paid) ...[
          const SizedBox(height: 8),
          ZV31ListRow(
            key: Key('operation-${v.id}'),
            title: v.fullTitle,
            subtitle: formatDay(s.lang, v.start),
            trailing: price(s, false, v.payable),
            onTap: () => openVisit(context, beauty, v.id),
          ),
        ],
      ],
    );
  }
}
