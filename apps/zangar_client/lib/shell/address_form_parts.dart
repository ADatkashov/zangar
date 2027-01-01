import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Center pin with the translucent radius circle of refs 19/33 (the real map renders under it).
class MapPinWithRadius extends StatelessWidget {
  const MapPinWithRadius({super.key, this.big = true});

  final bool big;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return IgnorePointer(
      child: Align(
        child: Stack(
          alignment: Alignment.center,
          children: [
            LayoutBuilder(
              builder: (context, box) {
                final diameter = box.maxHeight * (big ? 0.45 : 0.72);
                return Container(
                  width: diameter,
                  height: diameter,
                  decoration: BoxDecoration(
                    color: c.accent.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(color: c.accent.withValues(alpha: 0.35), width: 1.4),
                  ),
                );
              },
            ),
            Padding(padding: EdgeInsets.only(bottom: u(64)), child: const ZMapPin()),
          ],
        ),
      ),
    );
  }
}
