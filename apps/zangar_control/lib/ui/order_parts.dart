import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'control_palette.dart';

const orderAccent = controlViolet;

/// Icon + title row that heads a card in the order details.
class OrderSectionTitle extends StatelessWidget {
  const OrderSectionTitle(this.icon, this.title, {super.key});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Row(
      children: [
        Icon(icon, size: 19, color: orderAccent),
        const SizedBox(width: ZSpace.xs),
        Expanded(child: Text(title, style: t.titleSmall)),
      ],
    );
  }
}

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
