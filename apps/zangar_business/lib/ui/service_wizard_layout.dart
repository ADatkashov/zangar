import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

Widget wizardHeading(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: Text(text, style: ZV31Text.title.copyWith(color: ZV31.of(context).ink)),
);

/// The explanation line under a field or a list.
Widget wizardInfo(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: Text(text, style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted)),
);

/// The five-segment progress bar with «Шаг n из 5».
class ServiceStepper extends StatelessWidget {
  const ServiceStepper({super.key, required this.step, required this.labels, required this.caption});
  final int step;

  /// Step names, read out by assistive technology.
  final List<String> labels;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Semantics(
      key: const Key('wiz-stepper'),
      container: true,
      label: '$caption, ${labels[step]}',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                for (var i = 0; i < labels.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: Container(
                      key: Key('wiz-step-$i'),
                      height: 6,
                      decoration: BoxDecoration(
                        color: i <= step ? z.primary : z.surfaceAlt,
                        borderRadius: BorderRadius.circular(z.radiusFull),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Text(caption, style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
          ],
        ),
      ),
    );
  }
}
