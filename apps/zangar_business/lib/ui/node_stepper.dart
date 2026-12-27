import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_colors.dart';


/// Horizontal stepper of the white cards (refs 24/25): done = filled check,
/// current = violet node, pending = empty ring, joined by one line that is
/// violet up to the current node. Times come only from the server.
class NodeStepper extends StatelessWidget {
  const NodeStepper({
    super.key,
    required this.labels,
    required this.current,
    this.times = const [],
    this.allDone = false,
    this.playCurrent = false,
  });

  final List<String> labels;
  final int current;

  /// Parallel to [labels]; an empty or missing entry shows no time.
  final List<String> times;
  final bool allDone;

  /// Ref 24 marks the current node with a play glyph, ref 25 with a ring and dot.
  final bool playCurrent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    Widget node(int i) {
      final done = allDone || i < current;
      final active = !done && i == current;
      final filled = done || (active && playCurrent);
      return Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: filled ? BizColors.brand : colors.card,
          border: Border.all(color: done || active ? BizColors.brand : colors.outline, width: 2),
        ),
        child: done
            ? const Icon(Icons.check, size: 16, color: Colors.white)
            : !active
            ? null
            : playCurrent
            ? const Icon(Icons.play_arrow, size: 16, color: Colors.white)
            : Container(width: 14, height: 14, decoration: const BoxDecoration(color: BizColors.brand, shape: BoxShape.circle)),
      );
    }

    Widget line(bool visible, bool passed) =>
        Expanded(child: Container(height: 2, color: !visible ? Colors.transparent : passed ? BizColors.brand : colors.outline));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    line(i > 0, allDone || i <= current),
                    node(i),
                    line(i < labels.length - 1, allDone || i < current),
                  ],
                ),
                const SizedBox(height: ZSpace.xs),
                // Long labels take one word per line and shrink when needed: a word never breaks in the middle.
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      labels[i].length > 10 ? labels[i].replaceAll(' ', '\n') : labels[i],
                      textAlign: TextAlign.center,
                      softWrap: false,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: !allDone && i == current ? BizColors.brand : allDone || i < current ? colors.ink : colors.muted,
                        fontWeight: i == current ? FontWeight.w700 : null,
                      ),
                    ),
                  ),
                ),
                if (i < times.length && times[i].isNotEmpty)
                  Text(times[i], style: theme.textTheme.bodySmall?.copyWith(color: !allDone && i == current ? BizColors.brand : colors.muted)),
              ],
            ),
          ),
      ],
    );
  }
}
