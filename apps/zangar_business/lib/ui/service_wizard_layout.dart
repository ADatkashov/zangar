import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_colors.dart';

Widget wizardHeading(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.only(bottom: ZSpace.sm),
  child: Text(text, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 20)),
);

Widget wizardCard(BuildContext context, Widget child) {
  final z = ZangarColors.of(context);
  return DecoratedBox(
    decoration: BoxDecoration(
      color: z.card,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: z.outline.withValues(alpha: .6)),
      boxShadow: const [BoxShadow(color: BizColors.shadow, blurRadius: 12, offset: Offset(0, 3))],
    ),
    child: Padding(padding: const EdgeInsets.all(ZSpace.md), child: child),
  );
}

Widget wizardInfo(BuildContext context, String text) {
  final z = ZangarColors.of(context);
  return DecoratedBox(
    decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(14)),
    child: Padding(
      padding: const EdgeInsets.all(ZSpace.sm + 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 20, color: z.primary),
          const SizedBox(width: ZSpace.sm),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodySmall)),
        ],
      ),
    ),
  );
}

class ServiceStepper extends StatelessWidget {
  const ServiceStepper({super.key, required this.step, required this.labels});
  final int step;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return DecoratedBox(
      key: const Key('wiz-stepper'),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [BoxShadow(color: BizColors.shadowStrong, blurRadius: 12, offset: Offset(0, 4))],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Row(
            children: [
              for (var i = 0; i < labels.length; i++)
                Expanded(
                  child: Semantics(
                    label: labels[i],
                    selected: i == step,
                    child: Column(
                      key: Key('wiz-step-$i'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                height: 2,
                                color: i == 0 ? Colors.transparent : (i <= step ? z.primary : const Color(0xFFD9D4EA)),
                              ),
                            ),
                            _dot(i, z),
                            Expanded(
                              child: Container(
                                height: 2,
                                color: i == labels.length - 1
                                    ? Colors.transparent
                                    : (i < step ? z.primary : const Color(0xFFD9D4EA)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          labels[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: i == step ? FontWeight.w700 : FontWeight.w500,
                            color: i == step ? z.primary : const Color(0xFF3A3A5C),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dot(int i, ZangarColors z) {
    final done = i < step;
    final active = i == step;
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? z.primary : Colors.white,
        border: Border.all(color: (done || active) ? z.primary : const Color(0xFFC9C3E0), width: active ? 4.5 : 2),
      ),
      child: done ? const Icon(Icons.check, size: 11, color: Colors.white) : null,
    );
  }
}
