import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'onboarding_text.dart';

/// The uploaded company logo in the 40 px leading slot of a list row (127:140534).
class OnboardingLogo extends StatelessWidget {
  const OnboardingLogo(this.url, {super.key});
  final String url;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(ZV31.of(context).radiusThumb),
    child: Image.network(
      url,
      height: 40,
      width: 40,
      fit: BoxFit.contain,
      semanticLabel: onboardingText(context, 'logo'),
      errorBuilder: (_, _, _) => const SizedBox.square(dimension: 40),
    ),
  );
}
