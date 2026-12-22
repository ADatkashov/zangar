import 'package:material_ui/material_ui.dart';

import '../ui/pro_brand.dart';
import '../ui/pro_palette.dart';

/// Restoring-session screen (ref 1): the Pro ribbon house mark over the wordmark on the cream ground.
/// The reference shows no progress indicator; a small, quiet one stays at the bottom so a slow
/// session restore is not a frozen-looking screen (kept deviation, recorded in the matrix).
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // The splash reference's own cream ground (#FBF6F0) differs by a few levels from the app ground.
    final light = Theme.of(context).brightness == Brightness.light;
    return Scaffold(
      key: const Key('splash'),
      backgroundColor: light ? const Color(0xFFFBF6F0) : null,
      body: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth.clamp(0, 520).toDouble();
          return Stack(
            children: [
              // Reference (900x1600): mark top at 33% of the height, mark 40% of the width.
              Positioned(
                top: c.maxHeight * 0.33,
                left: 0,
                right: 0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ProHouseMark(size: w * 0.405),
                    SizedBox(height: w * 0.005),
                    ProWordmark(scale: w * 0.655 / 205),
                  ],
                ),
              ),
              Positioned(
                bottom: c.maxHeight * 0.07,
                left: 0,
                right: 0,
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: ProPalette.emeraldBright.withValues(alpha: 0.6),
                      semanticsLabel: 'ZANGAR PRO',
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
