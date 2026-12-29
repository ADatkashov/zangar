import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import '../../shell/ref_card.dart';
import 'money_model.dart';
import 'period_sheet.dart';

/// A page whose header chooses the period and whose body shows the totals of it.
class PeriodPage extends StatefulWidget {
  const PeriodPage({super.key, required this.api, required this.title, required this.periods, required this.builder,
      this.initial = Period.month, this.actions});
  final BeautyApi api;
  final String title;
  final List<Period> periods;
  final Period initial;
  final List<Widget>? actions;
  final List<Widget> Function(BuildContext context, MoneyStats stats, Future<void> Function() reload) builder;

  @override
  State<PeriodPage> createState() => _PeriodPageState();
}

class _PeriodPageState extends State<PeriodPage> {
  late Period _period = widget.initial;
  DateTimeRange? _custom;

  Future<void> _select(int index) async {
    final next = widget.periods[index];
    if (next == Period.custom) {
      final picked = await showPeriodSheet(context, periodRange(_period, CityTime.now(), _custom));
      if (picked == null || !mounted) return;
      _custom = picked;
    }
    setState(() => _period = next);
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final range = periodRange(_period, CityTime.now(), _custom);
    return BeautyPage(
      title: widget.title,
      actions: widget.actions,
      pills: BeautySegments(
        labels: [for (final p in widget.periods) s[p == Period.custom ? 'period' : p.name]],
        selected: widget.periods.indexOf(_period),
        onSelected: _select,
      ),
      body: BeautyLoad<AppointmentList>(
        key: ValueKey('${range.start}-${range.end}'),
        load: () => widget.api.appointmentList(from: range.start, to: range.end),
        builder: (context, all, reload) => BeautyList(children: [
          if (all.truncated) BeautyNote(s['truncated'], warning: true),
          Text('${day(context, range.start)} – ${day(context, range.end)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
          ...widget.builder(context, MoneyStats(all.items, range), reload),
        ]),
      ),
    );
  }
}

/// A number over its label.
class StatTile extends StatelessWidget {
  const StatTile(this.value, this.label, {super.key});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return RefCard(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        Text(label, style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
      ]),
    );
  }
}

/// Equal-height tiles in one row.
class StatRow extends StatelessWidget {
  const StatRow(this.tiles, {super.key});
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, tile) in tiles.indexed) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: tile)],
        ]),
      );
}
