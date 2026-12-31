import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import '../ui/ref_colors.dart';

/// Parts of the address screens: labelled fields of the form and the map pin.
Widget addressFieldLabel(BuildContext context, IconData icon, String label) {
  final u = context.hpx;
  final c = ZHomeColors.of(context);
  return Row(
    children: [
      Icon(icon, size: u(38), color: c.accent),
      SizedBox(width: u(14)),
      Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(29), weight: FontWeight.w700, color: c.ink))),
    ],
  );
}

Widget addressMiniField(BuildContext context, double Function(double) u, {required IconData icon, required String label, required Key fieldKey, required TextEditingController controller, required int limit}) {
  final c = ZHomeColors.of(context);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Icon(icon, size: u(36), color: c.accent),
          SizedBox(width: u(10)),
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(27), weight: FontWeight.w700, color: c.ink))),
        ],
      ),
      SizedBox(height: u(14)),
      addressField(context, key: fieldKey, controller: controller, limit: limit),
    ],
  );
}

Widget addressField(BuildContext context, {required Key key, required TextEditingController controller, required int limit, String? errorText, ValueChanged<String>? onChanged}) {
  final u = context.hpx;
  final c = ZHomeColors.of(context);
  return TextField(
    key: key,
    controller: controller, inputFormatters: [LengthLimitingTextInputFormatter(limit)],
    onChanged: onChanged,
    style: zHomeText(size: u(30), color: c.ink, height: 1.25),
    decoration: InputDecoration(
      filled: true,
      fillColor: c.card,
      errorText: errorText,
      errorStyle: zHomeText(size: u(25), color: refDanger),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(u(28)), borderSide: BorderSide(color: c.cardBorder, width: 1.2)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(u(28)), borderSide: BorderSide(color: c.cardBorder, width: 1.2)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(u(28)), borderSide: BorderSide(color: c.accent, width: 1.6)),
      contentPadding: EdgeInsets.symmetric(horizontal: u(30), vertical: u(20)),
    ),
  );
}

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
