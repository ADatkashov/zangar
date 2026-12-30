import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/ops/budget_api.dart';
import '../../localization/loc.dart';
import '../marketing_format.dart';
import '../marketing_lists.dart' show marketingStatusKind;
import 'budget_labels.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// Campaigns, promo codes and banners with a publication window, month by month, grouped by their first day in it.
class MarketingCalendarView extends StatefulWidget {
  const MarketingCalendarView({super.key, required this.api});
  final BudgetApi api;

  @override
  State<MarketingCalendarView> createState() => _MarketingCalendarViewState();
}

class _MarketingCalendarViewState extends State<MarketingCalendarView> {
  late DateTime _month = DateTime(businessNow().year, businessNow().month);
  String _type = '';

  /// Month boundary at midnight in the business time zone (UTC+5).
  static DateTime _boundary(DateTime m) => DateTime.utc(m.year, m.month).subtract(const Duration(hours: 5));

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.xs),
        child: Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          OpsMonthBar(prefix: 'cal', month: _month, onChanged: (m) => setState(() => _month = m)),
          OpsChips(
            prefix: 'cal-type',
            values: {'': l['mo.all'], for (final t in const ['campaign', 'promo_code', 'banner']) t: l['mo.cal.$t']},
            selected: _type,
            onSelected: (v) => setState(() => _type = v),
          ),
        ]),
      ),
      Expanded(
        child: OpsLoad<MarketingCalendar>(
          key: ValueKey(_month),
          prefix: 'cal',
          load: () => widget.api.calendar(_boundary(_month), _boundary(DateTime(_month.year, _month.month + 1))),
          builder: (context, d, _) => _list(context, d),
        ),
      ),
    ]);
  }

  Widget _list(BuildContext context, MarketingCalendar d) {
    final l = Loc.of(context);
    final days = <DateTime, List<CalendarEntry>>{};
    for (final e in d.items.where((e) => _type.isEmpty || e.type == _type)) {
      final start = e.startsAt;
      // An entry that began earlier is shown on the first day of the month.
      final day = start == null || start.year * 12 + start.month < _month.year * 12 + _month.month ? _month : DateTime(start.year, start.month, start.day);
      (days[day] ??= []).add(e);
    }
    final ordered = days.keys.toList()..sort();
    if (ordered.isEmpty) return OpsEmpty(key: const Key('cal-empty'), title: l['mo.cal.empty']);
    return ListView(
      key: const Key('cal-scroll'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        if (d.truncated) OpsNote(l['mo.truncated']),
        for (final day in ordered) ...[
          OpsTitle(shortDate(day)),
          for (final e in days[day]!) _entry(context, l, e),
        ],
      ],
    );
  }

  Widget _entry(BuildContext context, Loc l, CalendarEntry e) {
    final icon = switch (e.type) {
      'campaign' => Icons.campaign_outlined,
      'promo_code' => Icons.confirmation_number_outlined,
      _ => Icons.image_outlined,
    };
    final period = '${e.startsAt == null ? '…' : shortDate(e.startsAt!)} – ${e.endsAt == null ? '…' : shortDate(e.endsAt!)}';
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.xs),
      child: ZCard(
        key: Key('cal-${e.type}-${e.id}'),
        child: MergeSemantics(
          child: Row(children: [
            Icon(icon, semanticLabel: l['mo.cal.${e.type}']),
            const SizedBox(width: ZSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(e.title, style: Theme.of(context).textTheme.titleSmall),
                Text(
                  [l['mo.cal.${e.type}'], if (e.channel != null) codeLabel(l, 'mcCh', e.channel!), period].join(' · '),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ]),
            ),
            const SizedBox(width: ZSpace.xs),
            Flexible(child: ZStatusBadge(kind: marketingStatusKind(e.status), label: codeLabel(l, 'mcSt', e.status))),
          ]),
        ),
      ),
    );
  }
}
