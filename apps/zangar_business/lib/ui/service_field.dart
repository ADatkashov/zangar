import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_colors.dart';

/// Shared pieces of the service screens (refs 35-46).

/// Ref 35/36/42: bold label (red star when required) above the control.
class LabeledField extends StatelessWidget {
  const LabeledField({super.key, required this.label, required this.child, this.isRequired = false});
  final String label;
  final Widget child;
  final bool isRequired;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text.rich(
          TextSpan(
            text: label,
            children: [if (isRequired) TextSpan(text: ' *', style: TextStyle(color: ZangarColors.of(context).danger))],
          ),
          style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        child,
      ],
    ),
  );
}

/// Ref 45/46 soft white card (no hard border, violet shadow).
class SoftCard extends StatelessWidget {
  const SoftCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(ZSpace.md)});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final radius = BorderRadius.circular(18);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [BoxShadow(color: Color(0x1A2A0C8C), blurRadius: 14, offset: Offset(0, 3))],
      ),
      child: Material(
        color: z.card,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: z.outline.withValues(alpha: .35))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

/// Ref 46 catalog state pill: filled check for active, pause for hidden. Lifecycle wins.
class ServiceStatePill extends StatelessWidget {
  const ServiceStatePill({super.key, required this.label, required this.live});
  final String label;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final fg = live ? z.success.fg : z.muted;
    return DecoratedBox(
      decoration: BoxDecoration(color: live ? z.success.bg : z.skeleton, borderRadius: BorderRadius.circular(999)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(live ? Icons.check_circle : Icons.pause_circle, size: 16, color: fg),
            const SizedBox(width: 6),
            Flexible(child: Text(label, style: TextStyle(color: fg, fontSize: 13, fontWeight: FontWeight.w600))),
          ],
        ),
      ),
    );
  }
}

/// Dashed violet frame of the «add photo» targets (refs 37, 42).
class DashedBorderPainter extends CustomPainter {
  const DashedBorderPainter({required this.color, required this.radius});
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 12) {
        canvas.drawPath(m.extractPath(d, (d + 7).clamp(0, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(DashedBorderPainter old) => old.color != color;
}

/// Dashed «add photo» square (ref 42).
class AddPhotoTile extends StatelessWidget {
  const AddPhotoTile({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: CustomPaint(
          painter: DashedBorderPainter(color: z.primary.withValues(alpha: .6), radius: 14),
          child: SizedBox(
            width: 104,
            height: 104,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add, color: z.primary, size: 30),
                Text(label, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: z.primary, fontSize: 13, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// White round «×» on a photo (refs 37, 42).
class RemovePhotoButton extends StatelessWidget {
  const RemovePhotoButton({super.key, required this.tooltip, required this.onTap});
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: Colors.white,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: const Padding(padding: EdgeInsets.all(5), child: Icon(Icons.close, size: 18, color: BizColors.ink)),
      ),
    ),
  );
}

/// «Главное» badge of the first photo.
class MainPhotoBadge extends StatelessWidget {
  const MainPhotoBadge({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: ZangarColors.of(context).primary, borderRadius: BorderRadius.circular(8)),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
    ),
  );
}
