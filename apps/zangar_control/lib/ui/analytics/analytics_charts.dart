import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../section_layout.dart';

const anaViolet = Color(0xFF7939E4);
const anaGreen = Color(0xFF2FA46E);
const anaAmber = Color(0xFFF59E0B);

/// Categorical palette for donut slices (primary violet first, neutral grey last for "other").
const anaPalette = <Color>[
  Color(0xFF7939E4),
  Color(0xFF3B82F6),
  Color(0xFF14B8A6),
  Color(0xFFF59E0B),
  Color(0xFFEC4899),
];
const anaOtherColor = Color(0xFF9AA1AD);

Widget anaKpi(
  BuildContext context,
  String key,
  String label,
  String value,
  IconData icon,
  Color tint,
) => zKpiTile(context, key, label, value, icon, tint);

List<MapEntry<String, int>> anaTop(Map<String, int> m, int n) {
  final entries = m.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return entries.take(n).toList();
}

/// Card with a title and horizontal bars (count + share) for [rows].
class AnaGroupCard extends StatelessWidget {
  const AnaGroupCard({
    super.key,
    required this.title,
    required this.rows,
    required this.label,
    required this.total,
    required this.emptyText,
  });
  final String title;
  final List<MapEntry<String, int>> rows;
  final String Function(String) label;
  final int total;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final maxCount = rows.isEmpty ? 0 : rows.first.value;
    return ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: t.titleMedium),
          const SizedBox(height: ZSpace.md),
          if (rows.isEmpty)
            Text(emptyText, style: t.bodyMedium)
          else
            for (final e in rows)
              AnaBarRow(
                label: label(e.key),
                count: e.value,
                max: maxCount,
                total: total,
              ),
        ],
      ),
    );
  }
}

class AnaBarRow extends StatelessWidget {
  const AnaBarRow({
    super.key,
    required this.label,
    required this.count,
    required this.max,
    required this.total,
  });
  final String label;
  final int count;
  final int max;
  final int total;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final frac = max <= 0 ? 0.0 : count / max;
    final share = total <= 0 ? 0 : (count * 100 / total).round();
    return Semantics(
      label: '$label, $count, $share%',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: ZSpace.xs),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Text(
                label,
                style: t.bodyMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: ZSpace.sm),
            Expanded(
              flex: 4,
              child: LayoutBuilder(
                builder: (context, bounds) => Container(
                  height: 10,
                  decoration: BoxDecoration(
                    color: z.outline.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: bounds.maxWidth * frac.clamp(0.0, 1.0),
                      height: 10,
                      decoration: BoxDecoration(
                        color: anaViolet,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: ZSpace.sm),
            SizedBox(
              width: 92,
              child: Text(
                '$count · $share%',
                style: t.bodySmall?.copyWith(color: z.muted),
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
  const AnaDonut({
    super.key,
    required this.slices,
    required this.centerValue,
    required this.centerLabel,
  });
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
                CustomPaint(
                  size: const Size(132, 132),
                  painter: DonutPainter([
                    for (final e in slices) (e.color, e.value),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.all(30),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            centerValue,
                            style: t.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            centerLabel,
                            style: t.bodySmall?.copyWith(color: z.muted),
                          ),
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
                    label:
                        '${e.label}, ${e.value}, ${total <= 0 ? 0 : (e.value * 100 / total).round()}%',
                    excludeSemantics: true,
                    child: Row(
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: e.color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: ZSpace.xs),
                        Expanded(
                          flex: 3,
                          child: Text(
                            e.label,
                            style: t.bodyMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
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
    final stepX = values.length == 1
        ? size.width
        : size.width / (values.length - 1);
    final points = [
      for (var i = 0; i < values.length; i++)
        Offset(
          i * stepX,
          size.height - (values[i] / maxV) * (size.height - 8) - 4,
        ),
    ];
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
