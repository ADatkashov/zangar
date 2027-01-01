import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';


/// The soft tile with a chevron that every back button of Pro shows (Design V2).
class ProBackTile extends StatelessWidget {
  const ProBackTile({super.key});

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(14)),
      child: Icon(
        Icons.chevron_left,
        size: 24,
        color: z.primary,
        semanticLabel: MaterialLocalizations.of(context).backButtonTooltip,
      ),
    );
  }
}

/// Header of a pushed screen (Design V2): back tile, title and an optional muted subtitle.
AppBar proSubAppBar(BuildContext context, String title, {String? subtitle, Key? backKey, bool centered = false}) {
  final z = ZangarColors.of(context);
  return AppBar(
    toolbarHeight: subtitle == null ? 64 : 84,
    automaticallyImplyLeading: false,
    leading: BackButton(key: backKey),
    centerTitle: centered,
    title: subtitle == null
        // A centred title (an order number) is scaled down rather than cut when it does not fit.
        ? (centered
              ? FittedBox(fit: BoxFit.scaleDown, child: Text(title, maxLines: 1))
              : Text(title, maxLines: 2, overflow: TextOverflow.ellipsis))
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: z.muted)),
            ],
          ),
  );
}

/// `V3/AppBar` Back: a plain arrow and a centred title that is scaled down rather than cut.
AppBar proV31BackAppBar(BuildContext context, String title, {Key? backKey}) {
  final theme = Theme.of(context);
  final z = ZangarColors.of(context);
  return AppBar(
    centerTitle: true,
    automaticallyImplyLeading: false,
    leading: Theme(
      data: theme.copyWith(
        actionIconTheme: ActionIconThemeData(
          backButtonIconBuilder: (context) => ZV31Icon(
            ZV31Glyph.arrowLeft,
            color: z.ink,
            semanticLabel: MaterialLocalizations.of(context).backButtonTooltip,
          ),
        ),
      ),
      child: BackButton(key: backKey),
    ),
    title: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(title, maxLines: 1, style: ZV31Text.subtitle.copyWith(color: z.ink)),
    ),
  );
}
