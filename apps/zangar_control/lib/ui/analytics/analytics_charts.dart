import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../finance_v31.dart';
import '../section_layout.dart';
import '../control_palette.dart';

const anaViolet = controlViolet;
const anaGreen = controlGreen;
const anaAmber = controlAmber;

/// Categorical palette for donut slices (primary violet first, neutral grey last for "other").
const anaPalette = <Color>[controlViolet, Color(0xFF3B82F6), Color(0xFF14B8A6), controlAmber, Color(0xFFEC4899)];
const anaOtherColor = Color(0xFF9AA1AD);

/// A V3.1 KPI tile; the icon and tint of the earlier design are not drawn.
Widget anaKpi(BuildContext context, String key, String label, String value, IconData icon, Color tint) => V31Surface(
  child: V31Kpi(key: Key(key), label: label, value: value),
);

List<MapEntry<String, int>> anaTop(Map<String, int> m, int n) {
  final entries = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  return entries.take(n).toList();
}

/// The KPI tiles of a tab share the row equally (frames 127:250893 to 127:251027); a phone keeps the shared grid.
Widget anaStrip(BuildContext context, List<Widget> children) => isCompactWidth(context)
    ? KpiStrip(children: children)
    : Row(
        children: [
          for (final (i, c) in children.indexed) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: c)],
        ],
      );

/// Card with a title and a plain «name — count» list (frames 127:250937, 127:250967, 127:251027).
class AnaGroupCard extends StatelessWidget {
  const AnaGroupCard({super.key, required this.title, required this.rows, required this.label, required this.emptyText});
  final String title;
  final List<MapEntry<String, int>> rows;
  final String Function(String) label;
  final String emptyText;

  @override
  Widget build(BuildContext context) => V31Surface(child: Builder(builder: _card));

  Widget _card(BuildContext context) {
    final z = ZV31.of(context);
    return V31Card(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (rows.isEmpty)
            V31Note(emptyText)
          else
            for (final e in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label(e.key),
                        style: ZV31Text.body.copyWith(color: z.inkMuted),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text('${e.value}', style: ZV31Text.label.copyWith(color: z.ink)),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

/// Two cards side by side where there is room, one under the other on a narrow screen.
Widget anaPair(Widget first, Widget second, {int firstFlex = 1, int secondFlex = 1}) => LayoutBuilder(
  builder: (context, box) => box.maxWidth < 760
      ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [first, const SizedBox(height: 16), second])
      : Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: firstFlex, child: first),
            const SizedBox(width: 16),
            Expanded(flex: secondFlex, child: second),
          ],
        ),
);

/// Upright bars with the value above and the label below. A long series scrolls and opens on its end.
class AnaColumns extends StatelessWidget {
  const AnaColumns({super.key, required this.values, required this.labels, this.height = 196});
  final List<num> values;
  final List<String> labels;

  /// The tallest bar: 196 on the clients card (frame 127:250893), 156 on the report preview (127:251109).
  final double height;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted);
    final top = values.fold<num>(1, (a, b) => b > a ? b : a);
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: box.maxWidth),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, v) in values.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('$v', style: style),
                      const SizedBox(height: 4),
                      Container(
                        width: 28,
                        height: v <= 0 ? 2 : height * v / top,
                        decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, borderRadius: BorderRadius.circular(12)),
                      ),
                      const SizedBox(height: 4),
                      Text(labels[i], style: style),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class AnaBarRow extends StatelessWidget {
  const AnaBarRow({super.key, required this.label, required this.count, required this.max, required this.total});
  final String label;
  final int count;
  final int max;
  final int total;

  @override
  Widget build(BuildContext context) => V31Surface(child: Builder(builder: _row));

  Widget _row(BuildContext context) {
    final z = ZV31.of(context);
    final share = total <= 0 ? 0 : (count * 100 / total).round();
    return Semantics(
      label: '$label, $count, $share%',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Text(
                label,
                style: ZV31Text.body.copyWith(color: z.ink),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 4,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(z.radiusFull),
                child: LinearProgressIndicator(
                  value: max <= 0 ? 0 : (count / max).clamp(0.0, 1.0),
                  minHeight: 10,
                  color: z.primary,
                  backgroundColor: z.surfaceAlt,
                ),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 92,
              child: Text(
                '$count · $share%',
                style: ZV31Text.caption.copyWith(color: z.inkMuted),
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One donut slice with its legend entry.
class DonutSlice {
  const DonutSlice(this.label, this.value, this.color);
  final String label;
  final int value;
  final Color color;
}

/// Donut (with the total in the hole, as the references do) plus a legend of count and share.
class AnaDonut extends StatelessWidget {
  const AnaDonut({super.key, required this.slices, required this.centerValue, required this.centerLabel});
  final List<DonutSlice> slices;
  final String centerValue;
  final String centerLabel;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final total = slices.fold<int>(0, (a, e) => a + e.value);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Semantics(
          label: '$centerLabel: $centerValue',
          excludeSemantics: true,
          child: SizedBox(
            width: 132,
            height: 132,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(size: const Size(132, 132), painter: DonutPainter([for (final e in slices) (e.color, e.value)])),
                Padding(
                  padding: const EdgeInsets.all(30),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(centerValue, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                        ),
                      ),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(centerLabel, style: t.bodySmall?.copyWith(color: z.muted)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: ZSpace.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final e in slices)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Semantics(
                    label: '${e.label}, ${e.value}, ${total <= 0 ? 0 : (e.value * 100 / total).round()}%',
                    excludeSemantics: true,
                    child: Row(
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(color: e.color, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: ZSpace.xs),
                        Expanded(
                          flex: 3,
                          child: Text(e.label, style: t.bodyMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                        Flexible(
                          flex: 2,
                          child: Text(
                            '${e.value} · ${total <= 0 ? 0 : (e.value * 100 / total).round()}%',
                            style: t.bodySmall?.copyWith(color: z.muted),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class AreaPainter extends CustomPainter {
  AreaPainter(this.values);
  final List<int> values;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 0 || size.height <= 0) return;
    final maxV = math.max(1, values.reduce(math.max));
    final stepX = values.length == 1 ? size.width : size.width / (values.length - 1);
    final points = [for (var i = 0; i < values.length; i++) Offset(i * stepX, size.height - (values[i] / maxV) * (size.height - 8) - 4)];
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      line.lineTo(p.dx, p.dy);
    }
    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..color = anaViolet.withValues(alpha: 0.18));
    canvas.drawPath(
      line,
      Paint()
        ..color = anaViolet
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(AreaPainter old) => old.values != values;
}

class DonutPainter extends CustomPainter {
  DonutPainter(this.segments);
  final List<(Color, int)> segments;

  @override
  void paint(Canvas canvas, Size size) {
    final total = segments.fold<int>(0, (a, e) => a + e.$2);
    if (total <= 0) return;
    final rect = Offset.zero & size;
    var start = -math.pi / 2;
    for (final (color, value) in segments) {
      final sweep = (value / total) * 2 * math.pi;
      canvas.drawArc(
        rect.deflate(14),
        start,
        sweep,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 20,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(DonutPainter old) => old.segments != segments;
}
