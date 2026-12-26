import 'package:material_ui/material_ui.dart';

import '../ui/biz_colors.dart';
import 'onboarding_text.dart';

class OnboardingLogo extends StatelessWidget {
  const OnboardingLogo(this.url, {super.key});
  final String url;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Image.network(
      url,
      height: 90,
      width: 90,
      fit: BoxFit.contain,
      semanticLabel: onboardingText(context, 'logo'),
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    ),
  );
}

/// Ref 06: tappable dashed add-logo tile next to the format hint.
class OnboardingLogoPicker extends StatelessWidget {
  const OnboardingLogoPicker({super.key, required this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? BizColors.violetPale : BizColors.violetDeep;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              key: const Key('logo-add'),
              borderRadius: BorderRadius.circular(18),
              onTap: onTap,
              child: CustomPaint(
                painter: _DashedBorder(accent.withValues(alpha: .4)),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 108),
                  child: SizedBox(
                    width: 124,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.photo_camera_outlined, color: accent, size: 32),
                        const SizedBox(height: 4),
                        Text(
                          onboardingText(context, 'upload'),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(color: accent, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: dark ? BizColors.brandSurfaceDark : const Color(0xFFF0EAFB),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                onboardingText(context, 'logoHint'),
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final outline = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)));
    for (final metric in outline.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 12) {
        canvas.drawPath(metric.extractPath(at, at + 7), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}
