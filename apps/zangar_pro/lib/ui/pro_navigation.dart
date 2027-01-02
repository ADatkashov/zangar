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
