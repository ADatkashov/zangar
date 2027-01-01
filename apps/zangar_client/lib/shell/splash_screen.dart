import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';

/// Shown while the stored session is restored (reference 24: near-black indigo with glowing ribbon rims, the gem
/// mark, ZANGAR wordmark, tagline). No network is needed for this step, so it is brief. The reference draws three
/// pager dots; here they are the loading indicator itself ([ZangarLoadingDots]) rather than carousel decoration,
/// so the splash shows an honest loading state without implying navigation.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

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
                      // V3.1 127:102718: the mark beside the wordmark. It shrinks instead of breaking on narrow screens.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const ZangarGemMark(size: 56),
                          const SizedBox(width: 8),
                          Text('ZANGAR', textScaler: TextScaler.noScaling, style: ZV31Text.headline.copyWith(color: Colors.white, fontSize: 36)),
                        ]),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        s['splashTagline'],
                        textAlign: TextAlign.center,
                        style: ZV31Text.subtitle.copyWith(color: Colors.white.withValues(alpha: 0.85)),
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
