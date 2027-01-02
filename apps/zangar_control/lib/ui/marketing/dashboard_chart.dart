import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'marketing_format.dart';

/// Daily bars with the value above and the day of month below (Figma 127:249481). On a narrow card only every n-th
/// day is labelled, so the labels do not run into each other.
class DashboardChart extends StatelessWidget {
  const DashboardChart({super.key, required this.days, required this.values});
  final List<String> days;
  final List<int> values;

  static const _height = 220.0;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final max = values.fold<int>(0, (a, b) => b > a ? b : a);
    final caption = ZV31Text.caption.copyWith(color: z.inkMuted);
    final labelHeight = MediaQuery.textScalerOf(context).scale(20);
    return SizedBox(
      height: _height,
      child: LayoutBuilder(
        builder: (context, box) {
          final slot = box.maxWidth / values.length;
          final every = (32 / slot).ceil().clamp(1, values.length);
          Widget label(String text) => SizedBox(
            height: labelHeight,
            child: OverflowBox(
              maxWidth: slot * every,
              child: Text(text, style: caption, maxLines: 1),
            ),
          );
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < values.length; i++)
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      label(i % every == 0 ? spaced(values[i]) : ''),
                      Container(
                        width: (slot * 0.7).clamp(1, 28).toDouble(),
                        height: max == 0 ? 0 : (_height - 2 * labelHeight - 4) * values[i] / max,
                        decoration: BoxDecoration(color: z.primary, borderRadius: BorderRadius.circular(12)),
                      ),
                      const SizedBox(height: 4),
                      label(i % every == 0 ? _day(days[i]) : ''),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  static String _day(String iso) => iso.length >= 10 ? iso.substring(8, 10) : iso;
}
