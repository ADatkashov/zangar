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


/// Compact tile of the home grid (Stitch "Сервисы"): icon above the name. [onTap] == null renders the dashed "soon" tile.
class ServiceTile extends StatelessWidget {
  const ServiceTile({super.key, required this.icon, required this.title, this.onTap});
  final IconData icon;
  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final active = onTap != null;
    final content = Padding(
      padding: const EdgeInsets.all(ZSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(color: active ? z.primaryContainer : z.skeleton, borderRadius: BorderRadius.circular(ZSpace.radius)),
          child: Icon(icon, color: active ? z.onPrimaryContainer : z.muted),
        ),
        const SizedBox(height: ZSpace.lg),
        Text(title, style: t.titleMedium?.copyWith(color: active ? null : z.muted)),
      ]),
    );
    if (active) return Semantics(button: true, child: ZCard(onTap: onTap, child: Row(children: [Expanded(child: content)])));
    return CustomPaint(foregroundPainter: _DashedBorder(z.outline), child: content);
  }
}

class _DashedBorder extends CustomPainter {
  _DashedBorder(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(ZSpace.radius)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, (d + 6).clamp(0, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}
