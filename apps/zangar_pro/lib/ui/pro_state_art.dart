import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

Widget _mintBlob(BuildContext context, double width, double height, Widget child) {
  final z = ZangarColors.of(context);
  return Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [z.primary.withValues(alpha: 0.07), z.primary.withValues(alpha: 0.16)],
      ),
      borderRadius: BorderRadius.circular(height / 2),
    ),
    child: Center(child: child),
  );
}

/// Ref 5 waiting illustration: specialist — clock — company medallions on a mint blob.
class ProWaitingIllustration extends StatelessWidget {
  const ProWaitingIllustration({super.key});

  Widget _medallion(BuildContext context, IconData icon, double size) {
    final z = ZangarColors.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: z.card,
        shape: BoxShape.circle,
        border: Border.all(color: z.primary, width: 2),
      ),
      child: Icon(icon, color: z.primary, size: size * 0.52),
    );
  }

  Widget _dots(BuildContext context) {
    final z = ZangarColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++) ...[
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: z.primary, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => _mintBlob(
    context,
    330,
    250,
    Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _medallion(context, Icons.person, 72),
        const SizedBox(width: 10),
        _dots(context),
        const SizedBox(width: 10),
        _medallion(context, Icons.schedule, 60),
        const SizedBox(width: 10),
        _dots(context),
        const SizedBox(width: 10),
        _medallion(context, Icons.apartment, 72),
      ],
    ),
  );
}

/// Ref 9 deactivated illustration: ID badge with a red close badge on a mint blob.
class ProDeactivatedIllustration extends StatelessWidget {
  const ProDeactivatedIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return _mintBlob(
      context,
      330,
      165,
      Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: z.card,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: z.primary, width: 2),
            ),
            child: Icon(Icons.badge_outlined, color: z.primary, size: 76),
          ),
          Positioned(
            right: -18,
            bottom: -12,
            child: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(color: z.danger, shape: BoxShape.circle),
              child: const Icon(Icons.close, color: Colors.white, size: 30),
            ),
          ),
        ],
      ),
    );
  }
}
