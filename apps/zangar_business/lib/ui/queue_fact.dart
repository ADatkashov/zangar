import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// One icon-and-text line of a queue card.
class QueueFact extends StatelessWidget {
  const QueueFact({super.key, required this.icon, required this.value});

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = ZangarColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: colors.primary),
        const SizedBox(width: ZSpace.sm),
        Expanded(
          child: Text(value, style: TextStyle(color: colors.muted)),
        ),
      ],
    );
  }
}
