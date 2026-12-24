import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';

/// Ref 26: the route CTA pinned at the bottom.
class BuildRouteBar extends StatelessWidget {
  const BuildRouteBar({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton.icon(
          key: const Key('route-start'),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            backgroundColor: z.primary,
            foregroundColor: z.onPrimary,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          onPressed: onPressed,
          icon: const Icon(Icons.navigation_outlined, size: 26),
          label: Text(Strings.of(context)['buildRoute']),
        ),
      ),
    );
  }
}
