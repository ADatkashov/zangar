import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';

/// Shown while the stored session is restored (reference 24: deep-violet waves, sparkle mark,
/// wordmark, tagline). No network is needed for this step, so it is brief.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      backgroundColor: const Color(0xFF2A0A5E),
      body: Container(
        key: const Key('splash'),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1E0648), Color(0xFF3B0F7A), Color(0xFF5B21B6)],
          ),
        ),
        child: Stack(
          children: [
            // Soft light waves sweeping the corners (reference 24 backdrop).
            Positioned(
              top: -140,
              left: -160,
              child: Transform.rotate(
                angle: -0.5,
                child: Container(
                  width: 420,
                  height: 420,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(210),
                    gradient: RadialGradient(
                      colors: [Colors.white.withValues(alpha: 0.20), Colors.white.withValues(alpha: 0)],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -180,
              right: -140,
              child: Transform.rotate(
                angle: -0.5,
                child: Container(
                  width: 460,
                  height: 460,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(230),
                    gradient: RadialGradient(
                      colors: [Colors.white.withValues(alpha: 0.16), Colors.white.withValues(alpha: 0)],
                    ),
                  ),
                ),
              ),
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ZangarSparkleMark(
                    size: 84,
                    colors: [Color(0xFFF472B6), Color(0xFFA855F7), Color(0xFF6366F1)],
                  ),
                  const SizedBox(height: ZSpace.lg),
                  Text(
                    'ZANGAR',
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, letterSpacing: 2),
                    textScaler: TextScaler.noScaling,
                  ),
                  const SizedBox(height: ZSpace.md),
                  Text(
                    s['splashTagline'],
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.white.withValues(alpha: 0.75)),
                  ),
                  const SizedBox(height: ZSpace.xl),
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
