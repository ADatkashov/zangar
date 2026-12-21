import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Scaffold(
      key: const Key('splash'),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: z.primaryContainer,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Icon(
                Icons.admin_panel_settings_outlined,
                size: 44,
                color: z.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: ZSpace.md),
            Text(
              'ZANGAR Control',
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
              textScaler: TextScaler.noScaling,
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
