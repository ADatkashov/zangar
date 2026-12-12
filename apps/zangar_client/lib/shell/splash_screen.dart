import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Shown while the stored session is restored. No network is needed for this step, so it is brief.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('splash'),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const FittedBox(
            fit: BoxFit.scaleDown,
            child: ZangarLogo(height: 56),
          ),
            const SizedBox(height: ZSpace.lg),
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          ],
        ),
      ),
    );
  }
}
