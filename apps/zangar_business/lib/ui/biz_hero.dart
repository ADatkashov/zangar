import 'package:material_ui/material_ui.dart';

/// Violet money and rating gradient of Business Design V2.
const moneyHeroGradient = LinearGradient(colors: [Color(0xFF291962), Color(0xFF5639B2), Color(0xFF7251D1)], stops: [0, .78, 1]);

/// The gradient card with a decorative ring.
class BizHero extends StatelessWidget {
  const BizHero({super.key, required this.gradient, required this.children});
  final Gradient gradient;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: gradient),
          child: Stack(children: [
            Positioned(
              right: -48,
              bottom: -95,
              child: Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                    shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: .07), width: 28)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
              ),
            ),
          ]),
        ),
      );
}
