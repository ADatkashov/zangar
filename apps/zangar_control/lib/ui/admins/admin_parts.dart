import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../localization/admin_strings.dart';
import '../control_palette.dart';

/// Underlined top tab (same look as Analytics/Finance); announced as a selected button.
class TopTab extends StatelessWidget {
  const TopTab({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Theme-aware: the fixed violet is below 4.5:1 on the dark background.
    final violet = Theme.of(context).tabBarTheme.labelColor ?? controlViolet;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: 12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: selected ? violet : Colors.transparent, width: 2)),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: selected ? violet : ZangarColors.of(context).muted,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

/// Labelled dropdown with an "all" entry (null value).
class FilterDrop extends StatelessWidget {
  const FilterDrop({
    super.key,
    required this.label,
    required this.allLabel,
    required this.value,
    required this.values,
    required this.onChanged,
    this.width = 190,
  });
  final String label;
  final String allLabel;
  final String? value;
  final Map<String, String> values;
  final ValueChanged<String?> onChanged;
  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: DropdownButtonFormField<String?>(
      initialValue: value,
      isExpanded: true,
      isDense: true,
      decoration: InputDecoration(labelText: label, isDense: true),
      items: [
        DropdownMenuItem<String?>(value: null, child: Text(allLabel, overflow: TextOverflow.ellipsis)),
        for (final e in values.entries)
          DropdownMenuItem<String?>(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis)),
      ],
      onChanged: onChanged,
    ),
  );
}

/// Buttons placed in a Row/Wrap: the theme's full-width minimum size would force an infinite width there.
const inlineButton = ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 48)));

IconData roleIcon(String role) => switch (role) {
  'super_admin' => Icons.workspace_premium_outlined,
  'support' => Icons.headset_mic_outlined,
  'finance' => Icons.account_balance_wallet_outlined,
  'catalog' => Icons.inventory_2_outlined,
  'analyst' => Icons.bar_chart,
  'marketing_admin' => Icons.campaign,
  'marketing_manager' => Icons.campaign_outlined,
  'marketing_analyst' => Icons.query_stats,
  _ => Icons.shield_outlined,
};

/// Role badge: icon + text (colour never carries the meaning alone).
class RolePill extends StatelessWidget {
  const RolePill({super.key, required this.role});
  final String role;

  @override
  Widget build(BuildContext context) {
    const violet = controlViolet;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: violet.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(roleIcon(role), size: 16, color: violet),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              AdminStrings.of(context).role(role),
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  final first = parts.first.characters.first;
  return (parts.length > 1 ? first + parts[1].characters.first : first).toUpperCase();
}

class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({super.key, required this.name, this.radius = 18});
  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CircleAvatar(
      radius: radius,
      backgroundColor: controlViolet.withValues(alpha: 0.14),
      child: Text(
        initialsOf(name),
        style: TextStyle(fontSize: radius * 0.7, fontWeight: FontWeight.w700, color: controlViolet),
      ),
    ),
  );
}

String shortId(String id) => id.length > 14 ? '${id.substring(0, 8)}…' : id;
