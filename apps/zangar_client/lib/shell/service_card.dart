import 'package:material_ui/material_ui.dart';

import '../ui/strings.dart';
import '../ui/theme.dart';

/// A ZANGAR platform service tile. [onTap] == null renders it as a non-interactive "soon" card (not a dead button).
class ServiceCard extends StatelessWidget {
  const ServiceCard({super.key, required this.icon, required this.title, required this.body, this.onTap});
  final IconData icon;
  final String title;
  final String body;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final active = onTap != null;
    return Semantics(
      button: active,
      child: ZCard(
        onTap: onTap,
        child: Row(children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: active ? z.primaryContainer : z.skeleton, borderRadius: BorderRadius.circular(ZSpace.radius)),
            child: Icon(icon, color: active ? z.onPrimaryContainer : z.muted),
          ),
          const SizedBox(width: ZSpace.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: t.titleMedium),
              const SizedBox(height: 2),
              Text(body, style: t.bodyMedium?.copyWith(color: z.muted)),
            ]),
          ),
          const SizedBox(width: ZSpace.sm),
          active ? Icon(Icons.chevron_right, color: z.muted) : Text(s['soon'], style: t.labelMedium?.copyWith(color: z.muted)),
        ]),
      ),
    );
  }
}

