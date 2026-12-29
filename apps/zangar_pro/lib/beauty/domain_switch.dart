import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

import 'strings.dart';

/// The V2 segmented control «Дом и ремонт / Красота», over the existing workspace controller. Nothing when the account
/// has one domain. This is the seam a shared control of `zangar_workspaces` can replace.
class ProDomainSwitch extends StatelessWidget {
  const ProDomainSwitch({super.key, this.padding = const EdgeInsets.fromLTRB(17, 4, 17, 10)});
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final controller = WorkspaceScope.switchable(context);
    if (controller == null) return const SizedBox.shrink();
    final s = BeautyStrings.of(context);
    final z = ZangarColors.of(context);
    return Padding(
      padding: padding,
      child: Container(
        key: const Key('domain-switch'),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            for (final (domain, icon, label) in [
              (WorkspaceDomain.homeServices, Icons.handyman_outlined, s['domainHome']),
              (WorkspaceDomain.beauty, Icons.content_cut, s['domainBeauty']),
            ])
              Expanded(child: _segment(context, controller, domain, icon, label)),
          ],
        ),
      ),
    );
  }

  Widget _segment(
    BuildContext context,
    WorkspaceController controller,
    WorkspaceDomain domain,
    IconData icon,
    String label,
  ) {
    final z = ZangarColors.of(context);
    final on = controller.current.domain == domain;
    final color = on ? z.primary : z.muted;
    return Semantics(
      selected: on,
      button: true,
      child: Material(
        color: on ? z.card : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: Key('domain-${domain.name}'),
          borderRadius: BorderRadius.circular(12),
          onTap: () => unawaited(controller.select(domain)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
