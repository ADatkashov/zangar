import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';

/// Shown while the stored session is restored (reference 24: near-black indigo with glowing ribbon rims, the gem
/// mark, ZANGAR wordmark, tagline). No network is needed for this step, so it is brief. The reference draws three
/// pager dots; here they are the loading indicator itself ([ZangarLoadingDots]) rather than carousel decoration,
/// so the splash shows an honest loading state without implying navigation.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  /// Wordmark tracking: the reference lettering is wider than the bundled face, so it is opened up by spacing.
  static const _tracking = 3.2;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ZIosStatusBarOnDark(child: Scaffold(
      backgroundColor: const Color(0xFF1B0462),
      body: ZangarSplashBackdrop(
        key: const Key('splash'),
        child: SafeArea(
          child: Stack(
            children: [
              Align(
                alignment: const Alignment(0, -0.10),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // The mark's artwork leaves air around it inside its box; trim it so the wordmark sits as close as the reference.
                      const SizedBox(height: 135, child: OverflowBox(maxHeight: 148, child: ZangarGemMark(size: 148))),
                      // Trailing tracking after the last glyph would shift the word left; balance it.
                      Padding(
                        padding: const EdgeInsets.only(left: _tracking),
                        child: Text(
                          'ZANGAR',
                          textScaler: TextScaler.noScaling,
                          style: zHomeText(size: 48, weight: FontWeight.w800, color: Colors.white, letterSpacing: _tracking, height: 1.1),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        s['splashTagline'],
                        textAlign: TextAlign.center,
                        style: zHomeText(size: 16, weight: FontWeight.w400, color: Colors.white.withValues(alpha: 0.82), height: 1.25),
                      ),
                    ],
                  ),
                ),
              ),
              Align(
                alignment: const Alignment(0, 0.615),
                child: ZangarLoadingDots(semanticLabel: s['splashLoading']),
              ),
            ],
          ),
        ),
      ),
    ));
  }
}
