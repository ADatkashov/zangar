import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import '../ui/pro_palette.dart';

const _bandGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [ProPalette.emeraldMid, ProPalette.emerald, ProPalette.emeraldDeep],
);

/// Profile sub-screen chrome of the owner references (66-75): emerald band with a back arrow and a
/// centered title (optional hint line), and the content on a rounded-top surface over the band.
/// [light] is the white-header variant of refs 73/75.
class ProfileGreenScaffold extends StatelessWidget {
  const ProfileGreenScaffold({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.bottom,
    this.light = false,
  });

  final String title;
  final String? subtitle;
  final Widget body;

  /// Pinned action area under the content (primary button), if the screen has one.
  final Widget? bottom;
  final bool light;

  Widget _statusBar(Widget header) =>
      light ? header : ZIosStatusBarOnDark(child: header);

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final surface = z.card;
    final fg = light ? z.ink : Colors.white;
    final subtitle = this.subtitle;
    return Scaffold(
      backgroundColor: light ? surface : ProPalette.emeraldDeep,
      body: Column(
        children: [
          _statusBar(
            Container(
              decoration: BoxDecoration(
                color: light ? surface : null,
                gradient: light ? null : _bandGradient,
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    4,
                    6,
                    4,
                    subtitle == null ? ZSpace.sm : ZSpace.lg,
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          BackButton(color: fg),
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: Text(
                              title,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: fg,
                                height: 1.25,
                              ),
                            ),
                            ),
                          ),
                          // Mirrors the back button so the title stays centered.
                          const SizedBox(width: kMinInteractiveDimension),
                        ],
                      ),
                      if (subtitle != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            subtitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: light ? z.muted : const Color(0xE6FFFFFF),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: light
                  ? BorderRadius.zero
                  : const BorderRadius.vertical(top: Radius.circular(24)),
              child: ColoredBox(color: surface, child: body),
            ),
          ),
          if (bottom != null)
            ColoredBox(
              color: surface,
              child: SafeArea(top: false, child: bottom!),
            ),
        ],
      ),
    );
  }
}
