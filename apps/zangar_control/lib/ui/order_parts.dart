import 'package:material_ui/material_ui.dart';
import 'control_palette.dart';

const orderAccent = controlViolet;

/// Round avatar with the first letter of the specialist name, a dash when unassigned.
class OrderInitialAvatar extends StatelessWidget {
  const OrderInitialAvatar({
    super.key,
    required this.name,
    required this.radius,
    required this.fontSize,
    this.fontWeight = FontWeight.w700,
  });

  final String? name;
  final double radius;
  final double fontSize;
  final FontWeight fontWeight;

  @override
  Widget build(BuildContext context) {
    final trimmed = (name ?? '').trim();
    return CircleAvatar(
      radius: radius,
      backgroundColor: orderAccent.withValues(alpha: 0.14),
      child: Text(
        trimmed.isEmpty ? '—' : trimmed.substring(0, 1),
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: fontWeight,
          color: orderAccent,
        ),
      ),
    );
  }
}
