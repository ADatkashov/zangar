import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

export '../ui/biz_kit.dart';
export 'salon_v31.dart';

/// The V3.1 salon header: a large title with the domain control on root screens, a centred title with a back arrow on
/// pushed ones.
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
    final z = ZV31.of(context);
    final back = onBack;
    final trailing = actions ?? const <Widget>[];
    final heading = titleWidget ??
        Semantics(
          header: true,
          child: Text(title!,
              textAlign: back == null ? TextAlign.start : TextAlign.center,
              style: (back == null ? ZV31Text.headline : ZV31Text.subtitle).copyWith(color: z.ink)),
        );
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(back == null ? 20 : 8, 6, back == null ? 8 : 8, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(children: [
              if (back != null)
                ZV31IconButton(
                    key: const Key('biz-back'),
                    glyph: ZV31Glyph.arrowLeft,
                    label: MaterialLocalizations.of(context).backButtonTooltip,
                    onPressed: back),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  heading,
                  if (subtitle != null)
                    Text(subtitle!,
                        textAlign: back == null ? TextAlign.start : TextAlign.center,
                        style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                ]),
              ),
              if (back != null && trailing.isEmpty) const SizedBox(width: 48) else ...trailing,
            ]),
          ),
          if (back == null) const Padding(padding: EdgeInsets.only(right: 12), child: WorkspaceSegments(padding: EdgeInsets.only(top: 8))),
          if (pills != null) Padding(padding: const EdgeInsets.only(top: 12), child: pills),
        ]),
      ),
    );
  }
}
