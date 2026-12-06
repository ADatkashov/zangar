import 'package:material_ui/material_ui.dart';

import '../ui/theme.dart';

/// Shown while the stored session is restored. No network is needed for this step, so it is brief.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      key: const Key('splash'),
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(28)),
            child: Icon(Icons.apps_rounded, size: 48, color: z.onPrimaryContainer),
          ),
          const SizedBox(height: ZSpace.md),
          Text('ZANGAR', style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 2), textScaler: TextScaler.noScaling),
          const SizedBox(height: ZSpace.lg),
          const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)),
        ]),
      ),
    );
  }
}
