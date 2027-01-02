import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/people_v31.dart';

/// One bar of [BeautyBars]: the count over it and the day under it.
typedef BeautyBar = ({String label, int value});

/// Appointments per day as the V3.1 bar card (127:247710, 127:248355). Day labels thin out when there are many.
class BeautyBars extends StatelessWidget {
  const BeautyBars({super.key, required this.title, required this.bars});
  final String title;
  final List<BeautyBar> bars;

  static const _height = 176.0;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final peak = bars.fold(0, (m, b) => b.value > m ? b.value : m);
    final every = (bars.length / 10).ceil();
    final caption = ZV31Text.caption.copyWith(color: z.inkMuted);
    Widget text(bool shown, String value) => SizedBox(
          height: MediaQuery.textScalerOf(context).scale(18),
          child: shown ? Text(value, softWrap: false, overflow: TextOverflow.visible, style: caption) : null,
        );
    return PCard(
      key: const Key('beauty-day-bars'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, bar) in bars.indexed)
                Expanded(
                  child: Semantics(
                    label: '${bar.label}: ${bar.value}',
                    excludeSemantics: true,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        text(i % every == 0, '${bar.value}'),
                        const SizedBox(height: 4),
                        Container(
                          width: 28,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          height: peak == 0 ? 2 : 2 + _height * bar.value / peak,
                          decoration: BoxDecoration(color: z.primary, borderRadius: BorderRadius.circular(z.radiusControl)),
                        ),
                        const SizedBox(height: 6),
                        text(i % every == 0, bar.label),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
