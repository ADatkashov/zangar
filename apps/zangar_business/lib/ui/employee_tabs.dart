import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_colors.dart';
import 'strings.dart';

/// Ref 56: the four sections of the employee profile.
enum EmployeeTab { info, schedule, orders, actions }

class EmployeeTabBar extends StatelessWidget {
  const EmployeeTabBar({super.key, required this.selected, required this.onSelected});

  final EmployeeTab selected;
  final ValueChanged<EmployeeTab> onSelected;

  static const _labels = {
    EmployeeTab.info: 'employeeTabInfo',
    EmployeeTab.schedule: 'employeeTabSchedule',
    EmployeeTab.orders: 'employeeTabOrders',
    EmployeeTab.actions: 'employeeTabActions',
  };

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final z = ZangarColors.of(context);
    final idle = theme.brightness == Brightness.dark ? BizColors.brandSurfaceDark : BizColors.brandTrack;
    return Row(
      children: [
        for (final tab in EmployeeTab.values) ...[
          if (tab != EmployeeTab.info) const SizedBox(width: ZSpace.xs),
          Expanded(
            child: Semantics(
              selected: tab == selected,
              button: true,
              child: Material(
                color: tab == selected ? z.primary : idle,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: Key('employee-tab-${tab.name}'),
                  onTap: () => onSelected(tab),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        s[_labels[tab]!],
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: tab == selected ? Colors.white : z.ink,
                          fontWeight: tab == selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
