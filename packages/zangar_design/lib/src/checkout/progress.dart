import 'package:material_ui/material_ui.dart';

import '../home/home_tokens.dart';
import '../service/service_components.dart';

/// Back arrow and the title of a checkout step.
class ZCheckoutHeader extends StatelessWidget {
  const ZCheckoutHeader({
    super.key,
    required this.title,
    required this.backLabel,
    required this.onBack,
    this.centerTitle = false,
  });
  final String title;
  final String backLabel;
  final VoidCallback? onBack;

  /// Center the title between the back button and an equal spacer (confirmation-style headers).
  final bool centerTitle;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Padding(
      padding: EdgeInsets.fromLTRB(u(14), u(14), u(37), u(8)),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: backLabel,
            child: InkWell(
              key: const Key('checkout-back'),
              customBorder: const CircleBorder(),
              onTap: onBack,
              child: SizedBox(
                // 48dp floor: u(96) shrinks below the Android tap-target minimum on narrow phones.
                width: u(96) < 48 ? 48 : u(96),
                height: u(96) < 48 ? 48 : u(96),
                child: Icon(
                  Icons.arrow_back_rounded,
                  size: u(54),
                  color: c.accent,
                ),
              ),
            ),
          ),
          SizedBox(width: u(6)),
          Expanded(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: centerTitle ? TextAlign.center : TextAlign.start,
              style: zHomeText(
                size: u(42),
                weight: FontWeight.w800,
                color: c.ink,
                height: 1.15,
              ),
            ),
          ),
          if (centerTitle) SizedBox(width: u(96)),
        ],
      ),
    );
  }
}

/// Four-step progress line. Steps before [current] are done (outlined check), [current] is filled, the rest are faded.
class ZCheckoutStepper extends StatelessWidget {
  const ZCheckoutStepper({
    super.key,
    required this.labels,
    required this.current,
  });
  final List<String> labels;
  final int current;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final n = labels.length;
    final dia = u(52);
    final large = zLargeText(context);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(37)),
      child: Semantics(
        label: '${current + 1}/$n ${labels[current]}',
        container: true,
        child: Column(
          children: [
            SizedBox(
              height: dia,
              child: LayoutBuilder(
                builder: (context, box) {
                  final w = box.maxWidth;
                  final cell = w / n;
                  final centers = [
                    for (var i = 0; i < n; i++) cell * i + cell / 2,
                  ];
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // line from the left edge to the first circle, between circles and out to the right edge
                      for (var i = -1; i < n; i++)
                        Positioned(
                          left: i < 0 ? 0 : centers[i],
                          width:
                              (i + 1 < n ? centers[i + 1] : w) -
                              (i < 0 ? 0 : centers[i]),
                          top: dia / 2 - u(1.5),
                          height: u(3),
                          child: ColoredBox(
                            color: (i + 1) <= current ? c.dotActive : c.dotIdle,
                          ),
                        ),
                      for (var i = 0; i < n; i++)
                        Positioned(
                          left: centers[i] - dia / 2,
                          top: 0,
                          child: _StepDot(
                            size: dia,
                            state: i < current ? 1 : (i == current ? 2 : 0),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            SizedBox(height: u(14)),
            Row(
              children: [
                for (var i = 0; i < n; i++)
                  Expanded(
                    child: Text(
                      labels[i],
                      textAlign: TextAlign.center,
                      maxLines: large ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: zHomeText(
                        size: u(24),
                        weight: i <= current
                            ? FontWeight.w800
                            : FontWeight.w500,
                        color: i <= current ? c.ink : c.hint,
                        height: 1.15,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({required this.size, required this.state});
  final double size;

  /// 0 = ahead (faded), 1 = done (outlined), 2 = current (filled).
  final int state;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final filled = state == 2;
    final faded = state == 0;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? c.dotActive : c.page,
        border: filled
            ? null
            : Border.all(color: faded ? c.dotIdle : c.dotActive, width: u(3.5)),
      ),
      child: Icon(
        Icons.check_rounded,
        size: u(30),
        color: filled ? Colors.white : (faded ? c.dotIdle : c.dotActive),
      ),
    );
  }
}
