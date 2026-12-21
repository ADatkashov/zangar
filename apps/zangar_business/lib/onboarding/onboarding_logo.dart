import 'package:material_ui/material_ui.dart';

import 'onboarding_text.dart';

class OnboardingLogo extends StatelessWidget {
  const OnboardingLogo(this.url, {super.key});
  final String url;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Image.network(
      url,
      height: 90,
      width: 90,
      fit: BoxFit.contain,
      semanticLabel: onboardingText(context, 'logo'),
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    ),
  );
}
