import 'package:material_ui/material_ui.dart';

import '../ui/pro_chrome.dart';

/// Restoring-session screen (ref 1): the Pro house mark over the wordmark on the cream ground.
/// A slim progress line is the only motion; it is hidden from screenshots by the settle step.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('splash'),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth.clamp(0, 520).toDouble();
            return Column(
          children: [
            const Spacer(flex: 10),
            ProHouseMark(size: w * 0.38),
            SizedBox(height: w * 0.02),
            ProWordmark(scale: w * 0.62 / 205),
            const Spacer(flex: 9),
            const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5)),
            const SizedBox(height: 40),
          ],
            );
          },
        ),
      ),
    );
  }
}
