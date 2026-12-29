import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';


export '../ui/biz_kit.dart';

/// Beauty headers and accents of Business Design V2; shared blocks are in ui/biz_kit.dart. The gradients have no token yet.
const beautyHeroGradient = LinearGradient(colors: [Color(0xFF6E2E60), Color(0xFF9B4E82), Color(0xFFBC749B)], stops: [0, .7, 1]);
const beautyAccentLine = Color(0xFFBC6F9C);

/// Title row on the page background, then the domain control (root screens) and the screen's own filters.
class BeautyHeader extends StatelessWidget {
  const BeautyHeader({super.key, this.title, this.titleWidget, this.subtitle, this.pills, this.actions, this.onBack});
  final String? title;
  final Widget? titleWidget;
  final String? subtitle;
  final Widget? pills;
  final List<Widget>? actions;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 12, ZSpace.md, ZSpace.xs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            if (onBack != null) ...[
              SoftIconButton(
                  key: const Key('biz-back'),
                  icon: Icons.chevron_left,
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: onBack!),
              const SizedBox(width: ZSpace.sm),
            ],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                titleWidget ??
                    Text(title!, style: t.titleLarge?.copyWith(fontSize: 23, fontWeight: FontWeight.w800, color: z.ink)),
                if (subtitle != null) Text(subtitle!, style: t.bodySmall?.copyWith(color: z.muted)),
              ]),
            ),
            ...?actions,
          ]),
          if (onBack == null) const WorkspaceSegments(padding: EdgeInsets.only(top: 12)),
          if (pills != null) Padding(padding: const EdgeInsets.only(top: 12), child: pills),
        ]),
      ),
    );
  }
}

/// The soft square button of the headers.
class SoftIconButton extends StatelessWidget {
  const SoftIconButton({super.key, required this.icon, required this.tooltip, required this.onPressed, this.badge});
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: ZSpace.xs),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: z.primaryContainer,
          foregroundColor: z.primary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        icon: badge ?? Icon(icon),
      ),
    );
  }
}
