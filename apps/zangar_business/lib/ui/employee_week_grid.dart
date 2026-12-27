import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'biz_colors.dart';
import 'strings.dart';

/// Ref 65: seven day columns against an hour axis. Every block is a real booking of the
/// specialist (slot .. slot + slotMinutes); an order without a duration snapshot is drawn
/// as one hour. Free time is simply the empty cells, there is no invented data.
class ActivityWeekGrid extends StatelessWidget {
  const ActivityWeekGrid({
    super.key,
    required this.weekStart,
    required this.selectedDay,
    required this.ordersOf,
    required this.isWorking,
    required this.onSelect,
    required this.onOpen,
  });

  final DateTime weekStart;
  final DateTime? selectedDay;
  final List<Order> Function(DateTime day) ordersOf;
  final bool Function(DateTime day) isWorking;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<Order> onOpen;

  static const double _hourHeight = 52;
  static const double _gutter = 46;

  static int _minutes(Order o) => o.slotMinutes ?? 60;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = theme.brightness == Brightness.dark;
    final days = [for (var i = 0; i < 7; i++) weekStart.add(Duration(days: i))];
    final all = [for (final d in days) ...ordersOf(d)];
    var first = 9;
    var last = 19;
    for (final o in all) {
      if (o.slot.hour < first) first = o.slot.hour;
      final end = o.slot.hour * 60 + o.slot.minute + _minutes(o);
      final endHour = (end / 60).ceil();
      if (endHour > last) last = endHour > 24 ? 24 : endHour;
    }
    final hours = last - first;
    final line = colors.outline.withValues(alpha: 0.5);
    final block = dark ? const Color(0xFF3A2A66) : const Color(0xFFE2D6FF);
    final labels = [s['mon'], s['tue'], s['wed'], s['thu'], s['fri'], s['sat'], s['sun']];
    final months = switch (s.lang) {
      'kk' => monthsKk,
      'en' => monthsEn,
      _ => monthsRu,
    };
    return Column(
      key: const Key('activity-week-grid'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const SizedBox(width: _gutter),
            for (final d in days)
              Expanded(
                child: GestureDetector(
                  key: Key('activity-week-day-${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}'),
                  onTap: () => onSelect(d),
                  behavior: HitTestBehavior.opaque,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: selectedDay == d
                          ? BizColors.brand
                          : isWorking(d)
                          ? Colors.transparent
                          : (dark ? BizColors.dangerSurfaceDark : BizColors.dangerSurface),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        children: [
                          Text(
                            labels[d.weekday - 1],
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: selectedDay == d ? Colors.white : null,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${d.day} ${months[d.month - 1]}',
                            maxLines: 1,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 10,
                              color: selectedDay == d ? Colors.white : colors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: ZSpace.xs),
        SizedBox(
          height: hours * _hourHeight + 8,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: _gutter,
                child: Stack(
                  children: [
                    for (var h = 0; h < hours; h++)
                      Positioned(
                        top: h * _hourHeight + 1,
                        left: 0,
                        child: Text(
                          '${(first + h).toString().padLeft(2, '0')}:00',
                          style: theme.textTheme.labelSmall?.copyWith(color: colors.muted),
                        ),
                      ),
                  ],
                ),
              ),
              for (final d in days)
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(border: Border(left: BorderSide(color: line))),
                    child: LayoutBuilder(
                      builder: (context, box) => Stack(
                        children: [
                          for (var h = 1; h < hours; h++)
                            Positioned(top: h * _hourHeight + 8, left: 0, right: 0, child: Divider(height: 1, color: line)),
                          for (final o in ordersOf(d))
                            Positioned(
                              top: ((o.slot.hour - first) * 60 + o.slot.minute) / 60 * _hourHeight + 9,
                              left: 1,
                              right: 1,
                              height: _minutes(o) / 60 * _hourHeight - 2,
                              child: Material(
                                color: block,
                                borderRadius: BorderRadius.circular(8),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  key: Key('week-grid-order-${o.id}'),
                                  onTap: () => onOpen(o),
                                  child: Padding(
                                    padding: const EdgeInsets.all(3),
                                    child: Text(
                                      '${_hm(o.slot)} – ${_hm(o.slot.add(Duration(minutes: _minutes(o))))}\n${o.serviceTitle}',
                                      overflow: TextOverflow.fade,
                                      style: theme.textTheme.labelSmall?.copyWith(fontSize: 9.5, height: 1.2),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: ZSpace.sm),
        Wrap(
          spacing: ZSpace.lg,
          runSpacing: ZSpace.xs,
          children: [
            _legend(context, block, s['activityLegendBusy']),
            _legend(context, dark ? BizColors.brandPanelDark : const Color(0xFFF5F1FF), s['activityLegendFree']),
          ],
        ),
      ],
    );
  }

  static String _hm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Widget _legend(BuildContext context, Color color, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(width: 18, height: 18, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(5))),
      const SizedBox(width: 8),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}
