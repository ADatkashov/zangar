import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/control_palette.dart';
import '../ui/strings.dart';
import 'control_section.dart';

/// Deep-violet sidebar measured from the canonical references (#402577 family). Kept app-local: shared-package tokens
/// stay untouched.
const _sidebarTop = Color(0xFF412778);
const _sidebarBottom = Color(0xFF3A1660);

class ControlSidebar extends StatelessWidget {
  const ControlSidebar({
    super.key,
    required this.destinations,
    required this.selected,
    required this.label,
    required this.onSelect,
    required this.collapsed,
    this.onToggleCollapse,
    this.popOnSelect = false,
  });

  final List<ControlSection> destinations;
  final ControlSection selected;
  final String Function(ControlSection) label;
  final ValueChanged<ControlSection> onSelect;
  final bool collapsed;
  final VoidCallback? onToggleCollapse;
  final bool popOnSelect;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Container(
      key: const Key('control-sidebar'),
      width: collapsed ? 76 : 252,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_sidebarTop, _sidebarBottom],
        ),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                collapsed ? 14 : 18,
                18,
                collapsed ? 14 : 18,
                20,
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: CustomPaint(
                      painter: ZangarMarkPainter(Colors.white),
                      size: const Size(38, 38),
                    ),
                  ),
                  if (!collapsed) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ZANGAR',
                            maxLines: 1,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.4,
                                ),
                          ),
                          Text(
                            'Control',
                            maxLines: 1,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.symmetric(horizontal: collapsed ? 10 : 12),
                children: [
                  for (final d in destinations)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: InkWell(
                        key: Key(d.key),
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          // The drawer closes first, so a discard question is not popped instead of it.
                          if (popOnSelect) Navigator.of(context).pop();
                          onSelect(d);
                        },
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: collapsed ? 10 : 12,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: selected == d
                                ? controlViolet
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                selected == d ? d.selectedIcon : d.icon,
                                size: 21,
                                color: selected == d
                                    ? Colors.white
                                    : Colors.white70,
                              ),
                              if (!collapsed) ...[
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    label(d),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: selected == d
                                              ? Colors.white
                                              : Colors.white70,
                                          fontWeight: selected == d
                                              ? FontWeight.w600
                                              : FontWeight.normal,
                                        ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (onToggleCollapse != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                child: InkWell(
                  key: const Key('sidebar-collapse'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: onToggleCollapse,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          collapsed
                              ? Icons.keyboard_double_arrow_right
                              : Icons.keyboard_double_arrow_left,
                          size: 20,
                          color: Colors.white70,
                        ),
                        if (!collapsed) ...[
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              s['navCollapse'],
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: Colors.white70),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
