import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_colors.dart';

typedef EmployeeAction = ({Key key, IconData icon, String label, VoidCallback onTap});

/// Ref 56 «Действия»: one card of icon rows with dividers and chevrons.
class EmployeeActionList extends StatelessWidget {
  const EmployeeActionList({super.key, required this.actions, this.enabled = true});

  final List<EmployeeAction> actions;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final violet = Theme.of(context).colorScheme.primary;
    return Material(
      color: z.card,
      elevation: 1,
      shadowColor: BizColors.shadow,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < actions.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 56, endIndent: 16, color: z.outline.withValues(alpha: 0.6)),
            InkWell(
              key: actions[i].key,
              onTap: enabled ? actions[i].onTap : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.md),
                child: Row(
                  children: [
                    Icon(actions[i].icon, color: violet),
                    const SizedBox(width: ZSpace.md),
                    Expanded(child: Text(actions[i].label, style: Theme.of(context).textTheme.titleSmall)),
                    Icon(Icons.chevron_right, color: violet),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
