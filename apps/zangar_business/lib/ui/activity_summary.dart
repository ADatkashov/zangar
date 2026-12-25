import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_colors.dart';
import 'specialist_presentation.dart';
import 'strings.dart';

/// Ref 53 footer tiles. A null value means the server data cannot give it: shown as «—».
class ActivitySummary extends StatelessWidget {
  const ActivitySummary({super.key, required this.orders, required this.freeMinutes, required this.loadPct});
  final int orders;
  final int? freeMinutes;
  final int? loadPct;

  String _ordersWord(Strings s, int n) {
    if (s.lang == 'kk') return s['activityOrder1'];
    if (s.lang == 'en') return n == 1 ? s['activityOrder1'] : s['activityOrder2'];
    return n % 10 == 1 && n % 100 != 11
        ? s['activityOrder1']
        : n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 10 || n % 100 >= 20)
        ? s['activityOrder2']
        : s['activityOrder5'];
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = theme.brightness == Brightness.dark;
    final free = freeMinutes;
    Widget tile(String key, Widget leading, Color tint, String value, String label) => Expanded(
      child: Container(
        key: Key(key),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: colors.outline),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: 14),
          decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(14)),
          child: Row(
            children: [
              leading,
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Fixed line height keeps the three tiles level when a long value scales down.
                    SizedBox(
                      height: MediaQuery.textScalerOf(context).scale(28),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(value, key: Key('$key-value'), maxLines: 1, softWrap: false, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(label, maxLines: 1, style: theme.textTheme.bodyMedium),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Row(
      children: [
        tile(
          'activity-summary-orders',
          const Icon(Icons.work_outline, color: BizColors.brand, size: 28),
          dark ? BizColors.brandSurfaceDark : BizColors.brandTrack,
          '$orders',
          _ordersWord(s, orders),
        ),
        const SizedBox(width: ZSpace.sm),
        tile(
          'activity-summary-free',
          const Icon(Icons.schedule_outlined, color: Color(0xFF2E9E4F), size: 28),
          dark ? const Color(0xFF14301F) : const Color(0xFFE9F9EF),
          free == null ? '—' : activityDuration(s.lang, free, compact: true),
          s['activityFreeLabel'],
        ),
        const SizedBox(width: ZSpace.sm),
        tile(
          'activity-summary-load',
          SizedBox(
            width: 40,
            height: 40,
            child: CustomPaint(painter: _DonutPainter(loadPct ?? 0, BizColors.brand, dark ? colors.skeleton : const Color(0xFFDDD3F8))),
          ),
          Colors.transparent,
          loadPct == null ? '—' : '$loadPct%',
          s['activityLoad'],
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter(this.fractionPct, this.color, this.track);

  final int fractionPct;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final stroke = size.width * 0.18;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    paint.color = track;
    canvas.drawArc(rect.deflate(stroke / 2), 0, size.shortestSide == 0 ? 0 : 6.283185307, false, paint);
    paint.color = color;
    final sweep = 6.283185307 * (fractionPct.clamp(0, 100) / 100);
    canvas.drawArc(rect.deflate(stroke / 2), -1.570796327, sweep, false, paint);
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.fractionPct != fractionPct || old.color != color || old.track != track;
}
