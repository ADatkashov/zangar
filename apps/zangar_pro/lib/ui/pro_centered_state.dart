import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Centered full-area state (refs 5/9/81–88): scrollable, max-width column with a big
/// title. The shared ZStateView scale (64dp icon, titleMedium) is too small for these
/// mock screens, so Pro renders its states locally (other apps keep the shared widget).
class ProCenteredState extends StatelessWidget {
  const ProCenteredState({super.key, required this.illustration, required this.title, this.message, this.note, this.child, this.titleSize = 26});
  final Widget illustration;
  final String title;
  final String? message;
  final String? note;
  final Widget? child;

  /// Title size: refs 81-85 use ~22 dp, the 86/87 error variants ~27-28 dp.
  final double titleSize;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.hasBoundedHeight ? box.maxHeight : 0),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(ZSpace.lg),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(child: FittedBox(fit: BoxFit.scaleDown, child: illustration)),
                    const SizedBox(height: 14),
                    Text(
                      title,
                      style: TextStyle(fontFamily: zV31FontFamily, fontSize: titleSize, fontWeight: FontWeight.w800, height: 1.2),
                      textAlign: TextAlign.center,
                    ),
                    if (message != null) ...[
                      const SizedBox(height: 14),
                      Text(
                        message!,
                        style: t.bodyLarge?.copyWith(color: z.muted, fontSize: 15, height: 1.4),
                        textAlign: TextAlign.center,
                      ),
                    ],
                    if (note != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        note!,
                        style: t.bodyMedium?.copyWith(color: z.muted),
                        textAlign: TextAlign.center,
                      ),
                    ],
                    if (child != null) ...[const SizedBox(height: 32), child!],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
