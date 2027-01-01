import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import '../ui/v2_blocks.dart';
import 'control_section.dart';

/// Groups of the V3.1 sidebar (Figma `V3/Control/Sidebar`, 127:101959), in its order. A null title is the
/// ungrouped head. Sections the frame has no row for stay reachable beside their neighbours.
const _groups = <(String?, List<ControlSection>)>[
  (null, [ControlSection.overview, ControlSection.indicators]),
  ('navQueues', [ControlSection.problems, ControlSection.disputesSupport, ControlSection.moderation, ControlSection.reviews]),
  ('navRecords', [ControlSection.orders, ControlSection.clients, ControlSection.business, ControlSection.specialists]),
  (
    'navStorefront',
    [ControlSection.catalog, ControlSection.homeScreen, ControlSection.geography, ControlSection.marketing],
  ),
  ('navMoneyData', [ControlSection.finance, ControlSection.analytics]),
  (
    'navPlatform',
    [
      ControlSection.admins,
      ControlSection.securityTrust,
      ControlSection.infrastructure,
      ControlSection.flags,
      ControlSection.audit,
      ControlSection.notifications,
      ControlSection.settings,
      ControlSection.security,
    ],
  ),
];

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
    this.width = 256,
    this.header,
  });

  /// Width when open; the phone drawer of `CT-V3-menu` is wider than the desktop bar.
  final double width;

  /// Shown under the wordmark (the direction switch on a phone).
  final Widget? header;

  final List<ControlSection> destinations;
  final ControlSection selected;
  final String Function(ControlSection) label;
  final ValueChanged<ControlSection> onSelect;
  final bool collapsed;
  final VoidCallback? onToggleCollapse;
  final bool popOnSelect;

  /// The sidebar is ported to V3.1, so it carries the Work theme while the screens beside it still use V2.
  @override
  Widget build(BuildContext context) => Theme(
    data: zangarV31Theme(ZV31Family.work, Theme.of(context).brightness),
    child: Builder(builder: _panel),
  );

  Widget _panel(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZV31.of(context);
    return Container(
      key: const Key('control-sidebar'),
      width: collapsed ? 76 : width,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(right: BorderSide(color: colors.divider)),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                collapsed ? ZSpace.sm : ZSpace.lg,
                ZSpace.sm,
                collapsed ? ZSpace.sm : ZSpace.lg,
                ZSpace.xs,
              ),
              child: collapsed
                  ? SizedBox(width: 38, height: 38, child: CustomPaint(painter: ZangarMarkPainter(colors.primary)))
                  : Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: ControlWordmark(
                        color: colors.ink,
                        accent: colors.primary,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
            ),
            if (header != null) Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 4), child: header),
            Expanded(
              // Every row is built, so keyboard and screen-reader users reach the ones below the fold.
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (title, sections) in _groups)
                      if (sections.any(destinations.contains)) ...[
                        if (title != null)
                          collapsed
                              ? const Divider(height: ZSpace.lg)
                              : Padding(
                                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                                  child: Semantics(
                                    header: true,
                                    child: Text(
                                      s[title],
                                      style: theme.textTheme.labelMedium?.copyWith(
                                        color: colors.inkMuted,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                        for (final d in sections)
                          if (destinations.contains(d)) _row(context, d),
                      ],
                  ],
                ),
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
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Row(
                      children: [
                        Icon(
                          collapsed ? Icons.keyboard_double_arrow_right : Icons.keyboard_double_arrow_left,
                          size: 20,
                          color: colors.inkMuted,
                        ),
                        if (!collapsed) ...[
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              s['navCollapse'],
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.inkMuted),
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

  Widget _row(BuildContext context, ControlSection d) {
    final theme = Theme.of(context);
    final colors = ZV31.of(context);
    final active = selected == d;
    final radius = BorderRadius.circular(colors.radiusControl);
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: active ? colors.primarySoft : Colors.transparent,
        borderRadius: radius,
        child: Semantics(
          selected: active,
          child: InkWell(
            key: Key(d.key),
            borderRadius: radius,
            onTap: () {
              // The drawer closes first, so a discard question is not popped instead of it.
              if (popOnSelect) Navigator.of(context).pop();
              onSelect(d);
            },
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: popOnSelect ? 48 : 36),
              child: Padding(
                padding: EdgeInsets.fromLTRB(collapsed ? 16 : 12, 7, collapsed ? 16 : 8, 7),
                child: Row(
                  children: [
                    Icon(
                      active ? d.selectedIcon : d.icon,
                      size: 20,
                      color: active ? colors.onPrimarySoft : colors.inkMuted,
                      semanticLabel: collapsed ? label(d) : null,
                    ),
                    if (!collapsed) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          label(d),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: active ? colors.onPrimarySoft : colors.ink,
                            fontWeight: active ? FontWeight.w600 : FontWeight.normal,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
