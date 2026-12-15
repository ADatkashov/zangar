import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';

/// Shown while the stored session is restored (reference 24: deep-indigo waves with glowing ribbons, the gem mark,
/// ZANGAR wordmark and tagline). No network is needed for this step, so it is brief. The reference's pager dots are not drawn:
/// the splash is not a carousel, so they would be decoration that implies navigation.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      backgroundColor: const Color(0xFF14085E),
      body: ZangarWaves.dark(
        key: const Key('splash'),
        child: SafeArea(
          child: Align(
            alignment: const Alignment(0, -0.06),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ZangarGemMark(size: 124),
                  const SizedBox(height: 10),
                  Text(
                    'ZANGAR',
                    textScaler: TextScaler.noScaling,
                    style: zHomeText(size: 44, weight: FontWeight.w800, color: Colors.white, letterSpacing: 0.8, height: 1.1),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    s['splashTagline'],
                    textAlign: TextAlign.center,
                    style: zHomeText(size: 14, weight: FontWeight.w500, color: Colors.white.withValues(alpha: 0.78), height: 1.35),
                  ),
                  const SizedBox(height: 48),
                  const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white70)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
