import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'domain.dart';
import 'host.dart';
import 'strings.dart';

/// The domain control of a screen header: one segment per domain, the current one raised. It takes its colours from the
/// theme and knows nothing about the app.
class DomainSegmentedControl extends StatelessWidget {
  const DomainSegmentedControl({super.key, required this.domains, required this.selected, required this.onSelected});
  final List<WorkspaceDomain> domains;
  final WorkspaceDomain selected;
  final ValueChanged<WorkspaceDomain> onSelected;

  @override
  Widget build(BuildContext context) {
    final s = WorkspaceStrings.of(context);
    // V3.1 draws this as `V3/Segmented`: labels only (127:141359, 127:142446).
    if (Theme.of(context).extension<ZV31>() != null) {
      return ZV31Segmented<WorkspaceDomain>(
        segments: {for (final domain in domains) domain: s.shortDomain(domain)},
        selected: selected,
        keyOf: (domain) => Key('domain-${domain.id}'),
        onSelected: (domain) {
          if (domain != selected) onSelected(domain);
        },
      );
    }
    final z = ZangarColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(ZSpace.xs),
      decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(ZSpace.radiusLarge)),
      child: Row(children: [
        for (final domain in domains)
          Expanded(
            child: Semantics(
              selected: domain == selected,
              button: true,
              child: Material(
                color: domain == selected ? z.card : Colors.transparent,
                borderRadius: BorderRadius.circular(ZSpace.radius),
                child: InkWell(
                  key: Key('domain-${domain.id}'),
                  borderRadius: BorderRadius.circular(ZSpace.radius),
                  onTap: domain == selected ? null : () => onSelected(domain),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 40),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(domain == WorkspaceDomain.beauty ? Icons.content_cut : Icons.build_outlined,
                          size: 16, color: domain == selected ? scheme.primary : z.muted),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(s.shortDomain(domain),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: domain == selected ? scheme.primary : z.muted)),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// [DomainSegmentedControl] wired to the [WorkspaceScope] above; nothing for a user with a single domain.
class WorkspaceSegments extends StatelessWidget {
  const WorkspaceSegments({super.key, this.padding = EdgeInsets.zero});
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final controller = WorkspaceScope.switchable(context);
    if (controller == null) return const SizedBox.shrink();
    return Padding(
      padding: padding,
      child: DomainSegmentedControl(
        domains: [for (final w in controller.workspaces) w.domain],
        selected: controller.current.domain,
        onSelected: (d) => unawaited(controller.select(d)),
      ),
    );
  }
}
