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
