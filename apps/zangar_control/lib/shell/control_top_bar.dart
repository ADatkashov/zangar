import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'control_domain.dart';
import 'shell_page.dart';

/// The V3.1 desktop top bar (Figma `V3/Control/TopBar`, 127:101988): title, direction, events, account.
///
/// Deviations: the frame's global search has no server endpoint and is left out; the operator profile carries no
/// name, so the account circle shows a person icon instead of initials; the theme switch is kept from V2.
class ControlTopBar extends StatelessWidget {
  const ControlTopBar({
    super.key,
    required this.title,
    required this.domains,
    required this.selected,
    required this.onSelectDomain,
    required this.onAccount,
    required this.onToggleTheme,
    this.subtitle,
    this.bell,
    this.page,
  });

  /// Set while an open page names the bar, replacing [title] and [subtitle]. The frames draw no arrow; without one the
  /// page has no visible way out.
  final ShellPageEntry? page;

  final String title;
  final String? subtitle;
  final List<ControlDomain> domains;

  /// `null` is Home Services.
  final ControlDomain? selected;
  final ValueChanged<ControlDomain?> onSelectDomain;
  final VoidCallback onAccount;
  final VoidCallback onToggleTheme;
  final Widget? bell;

  @override
  Widget build(BuildContext context) => Theme(
    data: zangarV31Theme(ZV31Family.work, Theme.of(context).brightness),
    child: Builder(builder: _bar),
  );

  Widget _bar(BuildContext context) {
    final onBack = page?.onBack;
    final second = page == null ? subtitle : null;
    final s = Strings.of(context);
    final text = Theme.of(context).textTheme;
    final colors = ZV31.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(horizontal: ZSpace.lg),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.divider)),
      ),
      child: Row(
        children: [
          if (onBack != null) ...[
            IconButton(
              key: page?.backKey ?? const Key('shell-back'),
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              icon: const ZV31Icon(ZV31Glyph.arrowLeft),
              onPressed: onBack,
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  page?.title ?? title,
                  key: const Key('shell-title'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleLarge?.copyWith(color: colors.ink, fontSize: 22, fontWeight: FontWeight.w700),
                ),
                if (second != null)
                  Text(
                    second,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(color: colors.inkMuted),
                  ),
              ],
            ),
          ),
          if (domains.isNotEmpty) ...[const SizedBox(width: 12), _direction(context, s)],
          const SizedBox(width: 12),
          ?bell,
          IconButton(
            key: const Key('theme-toggle'),
            tooltip: dark ? 'Light' : 'Dark',
            icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            onPressed: onToggleTheme,
          ),
          const SizedBox(width: ZSpace.xs),
          IconButton(
            key: const Key('admin-chip'),
            tooltip: s['adminTitle'],
            onPressed: onAccount,
            style: IconButton.styleFrom(backgroundColor: colors.primarySoft, foregroundColor: colors.onPrimarySoft),
            icon: const Icon(Icons.person_outline, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _direction(BuildContext context, Strings s) {
    final colors = ZV31.of(context);
    Widget item(ControlDomain? domain, String id, String labelKey, IconData icon) => MenuItemButton(
      key: Key('domain-$id'),
      leadingIcon: Icon(icon, size: 18),
      trailingIcon: selected == domain ? const Icon(Icons.check, size: 18) : null,
      onPressed: () => onSelectDomain(domain),
      child: Text(s[labelKey]),
    );
    return MenuAnchor(
      menuChildren: [item(null, 'home', 'domainHomeServices', Icons.handyman_outlined), for (final d in domains) item(d, d.id, d.nameKey, d.icon)],
      builder: (context, menu, _) => OutlinedButton(
        key: const Key('domain-switch'),
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.ink,
          side: BorderSide(color: colors.controlBorder),
          minimumSize: const Size(0, 40),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(colors.radiusControl)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(s[selected?.nameKey ?? 'domainHomeServices']),
            const SizedBox(width: ZSpace.xs),
            const ZV31Icon(ZV31Glyph.chevronDown, size: 16),
          ],
        ),
      ),
    );
  }
}
