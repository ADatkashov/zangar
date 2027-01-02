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

/// V3.1 domain chip of «Сегодня» (frame 127:204103): the current domain and a chevron; the other domain is picked from
/// its menu. Nothing when the account has one domain.
class ProDomainChip extends StatelessWidget {
  const ProDomainChip({super.key, this.padding = EdgeInsets.zero});
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final controller = WorkspaceScope.switchable(context);
    if (controller == null) return const SizedBox.shrink();
    return Padding(padding: padding, child: _menu(context, controller));
  }

  Widget _menu(BuildContext context, WorkspaceController controller) {
    final s = BeautyStrings.of(context);
    final current = controller.current.domain;
    String name(WorkspaceDomain d) => s[d == WorkspaceDomain.beauty ? 'domainBeauty' : 'domainHome'];
    return PopupMenuButton<WorkspaceDomain>(
      key: const Key('domain-switch'),
      tooltip: '',
      position: PopupMenuPosition.under,
      borderRadius: BorderRadius.circular(10),
      onSelected: (domain) => unawaited(controller.select(domain)),
      itemBuilder: (_) => [
        for (final w in controller.workspaces)
          CheckedPopupMenuItem<WorkspaceDomain>(
            key: Key('domain-${w.domain.name}'),
            value: w.domain,
            checked: w.domain == current,
            child: Text(name(w.domain)),
          ),
      ],
      child: _pill(context, name(current)),
    );
  }

  Widget _pill(BuildContext context, String label) {
    final z = ZV31.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.fromLTRB(12, 7, 10, 7),
      decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusChip)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(label, style: ZV31Text.label.copyWith(color: z.ink)),
          ),
          const SizedBox(width: 4),
          ZV31Icon(ZV31Glyph.chevronDown, size: 16, color: z.ink),
        ],
      ),
    );
  }
}
