import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

class RoundMapButton extends StatelessWidget {
  const RoundMapButton({super.key, required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Material(
      color: z.card,
      elevation: 3,
      shadowColor: Colors.black26,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(icon, size: 26, color: z.ink),
        ),
      ),
    );
  }
}

class MapZoomPill extends StatelessWidget {
  const MapZoomPill({super.key, required this.onIn, required this.onOut});
  final VoidCallback onIn;
  final VoidCallback onOut;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Material(
      color: z.card,
      elevation: 3,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            key: const Key('route-zoom-in'),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            onTap: onIn,
            child: SizedBox(width: 48, height: 48, child: Icon(Icons.add, size: 28, color: z.ink)),
          ),
          Divider(height: 1, indent: 10, endIndent: 10, color: z.outline),
          InkWell(
            key: const Key('route-zoom-out'),
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
            onTap: onOut,
            child: SizedBox(width: 48, height: 48, child: Icon(Icons.remove, size: 28, color: z.ink)),
          ),
        ],
      ),
    );
  }
}
