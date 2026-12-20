import 'package:material_ui/material_ui.dart';

import '../home/home_tokens.dart';

/// One stage of the "what next" list.
class ZNextStep {
  const ZNextStep({
    required this.title,
    required this.subtitle,
    required this.done,
  });
  final String title;
  final String subtitle;
  final bool done;
}

/// "Что дальше?" block: heading with an info icon and a white card with a vertical stepper.
class ZNextSteps extends StatelessWidget {
  const ZNextSteps({super.key, required this.title, required this.steps});
  final String title;
  final List<ZNextStep> steps;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Container(
      margin: EdgeInsets.symmetric(horizontal: u(30)),
      padding: EdgeInsets.fromLTRB(u(14), u(22), u(14), u(14)),
      decoration: BoxDecoration(
        color: c.tile,
        borderRadius: BorderRadius.circular(u(34)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.only(left: u(22), bottom: u(18)),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, size: u(52), color: c.icon),
                SizedBox(width: u(20)),
                Expanded(
                  child: Text(
                    title,
                    style: zHomeText(
                      size: u(31),
                      weight: FontWeight.w800,
                      color: c.ink,
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: u(28), vertical: u(14)),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(u(26)),
            ),
            child: Column(
              children: [
                for (var i = 0; i < steps.length; i++)
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: u(52),
                          child: Column(
                            children: [
                              Container(
                                width: u(50),
                                height: u(50),
                                margin: EdgeInsets.only(top: u(6)),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: steps[i].done ? c.dotActive : c.card,
                                  border: steps[i].done
                                      ? null
                                      : Border.all(
                                          color: c.dotIdle,
                                          width: u(3),
                                        ),
                                ),
                                child: steps[i].done
                                    ? Icon(
                                        Icons.check_rounded,
                                        size: u(32),
                                        color: Colors.white,
                                      )
                                    : null,
                              ),
                              if (i < steps.length - 1)
                                Expanded(
                                  child: Container(
                                    width: u(3),
                                    color: c.dotIdle,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        SizedBox(width: u(30)),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              top: u(2),
                              bottom: i < steps.length - 1 ? u(22) : u(8),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  steps[i].title,
                                  style: zHomeText(
                                    size: u(29),
                                    weight: FontWeight.w800,
                                    color: c.ink,
                                    height: 1.2,
                                  ),
                                ),
                                SizedBox(height: u(2)),
                                Text(
                                  steps[i].subtitle,
                                  style: zHomeText(
                                    size: u(24),
                                    color: c.hint,
                                    height: 1.25,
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
            ),
          ),
        ],
      ),
    );
  }
}
