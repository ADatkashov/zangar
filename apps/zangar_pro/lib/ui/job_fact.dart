import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

class JobFact extends StatelessWidget {
  const JobFact({super.key, required this.icon, required this.value});
  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = ZangarColors.of(context);
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(ZSpace.sm),
          ),
          child: Icon(icon, size: 20, color: colors.onPrimaryContainer),
        ),
        const SizedBox(width: ZSpace.sm),
        Expanded(child: Text(value)),
      ],
    );
  }
}

/// Small muted icon plus one line of text: the dense order cards of refs 35/36.
class JobLine extends StatelessWidget {
  const JobLine({super.key, required this.icon, required this.value});
  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Icon(icon, size: 17, color: z.muted),
          const SizedBox(width: 8),
          Expanded(child: Text(value, style: TextStyle(fontSize: 13.5, color: z.ink, height: 1.3))),
        ],
      ),
    );
  }
}
