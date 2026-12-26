import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';
import 'control_palette.dart';

/// Dedicated access-denied state (matrix slot 005, refs CTRL-002 / ref-055):
/// drawn lock illustration, honest explanation, and working exits to Home/Settings.
/// Shown when the server answers 403 for the current operator token.
class AccessDeniedScreen extends StatelessWidget {
  const AccessDeniedScreen({super.key, this.onHome, this.onSettings});

  final VoidCallback? onHome;
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final colors = ZangarColors.of(context);
    final wide =
        MediaQuery.sizeOf(context).width >= 960 &&
        MediaQuery.sizeOf(context).height >= 760;
    return ColoredBox(
      color: Theme.of(context).brightness == Brightness.dark
          ? colors.background
          : const Color(0xfff5f4fc),
      child: Center(
        child: SingleChildScrollView(
          child: SizedBox(
            width: 880,
            child: Padding(
              padding: const EdgeInsets.all(ZSpace.md),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? colors.card
                      : const Color(0xfffdfcff),
                  border: Border.all(
                    color: colors.outline.withValues(alpha: .6),
                  ),
                  borderRadius: BorderRadius.circular(wide ? 28 : 20),
                  boxShadow: [
                    BoxShadow(
                      color: controlSignInViolet.withValues(alpha: .07),
                      blurRadius: 40,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    vertical: wide ? 32 : 12,
                    horizontal: 8,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ExcludeSemantics(
                        child: SizedBox(
                          height: wide ? 330 : 120,
                          child: const FittedBox(child: _LockArt()),
                        ),
                      ),
                      const SizedBox(height: ZSpace.md),
                      Text(
                        s['forbiddenTitle'],
                        style: t.headlineSmall?.copyWith(
                          fontSize: wide ? 50 : 24,
                          fontWeight: FontWeight.w800,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: ZSpace.sm),
                      Text(
                        s['forbiddenBody'].replaceFirst(RegExp(r'\.$'), ''),
                        style: t.bodyMedium?.copyWith(
                          color: colors.muted,
                          fontSize: wide ? 23 : 16,
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      if (onHome != null || onSettings != null) ...[
                        SizedBox(height: wide ? 44 : ZSpace.lg),
                        if (onHome != null)
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 410),
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xff7123cc),
                                foregroundColor: Colors.white,
                                minimumSize: Size(
                                  double.infinity,
                                  wide ? 60 : 48,
                                ),
                                textStyle: t.titleMedium?.copyWith(
                                  fontSize: wide ? 23 : 16,
                                  fontWeight: FontWeight.w600,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              key: const Key('access-home'),
                              onPressed: onHome,
                              icon: const Icon(Icons.home_outlined),
                              label: Text(
                                s['accessHome'],
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        if (onHome != null && onSettings != null)
                          SizedBox(height: wide ? 12 : 4),
                        if (onSettings != null)
                          TextButton.icon(
                            key: const Key('access-settings'),
                            onPressed: onSettings,
                            style: TextButton.styleFrom(
                              foregroundColor: controlSignInViolet,
                            ),
                            icon: const Icon(Icons.settings_outlined),
                            label: Text(
                              s['tabSettings'],
                              style: TextStyle(
                                fontSize: wide ? 21 : 16,
                                fontWeight: FontWeight.w600,
                              ),
                              textAlign: TextAlign.center,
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
      ),
    );
  }
}

class _LockArt extends StatelessWidget {
  const _LockArt();
  @override
  Widget build(BuildContext context) {
    const purple = Color(0xff9962fb);
    return SizedBox(
      width: 480,
      height: 300,
      child: Stack(
        children: [
          for (final point in const [
            Offset(34, 26),
            Offset(146, 6),
            Offset(244, 60),
            Offset(0, 112),
            Offset(126, 108),
          ])
            Positioned(
              left: point.dx,
              top: point.dy,
              child: Container(
                width: 218,
                height: 186,
                decoration: BoxDecoration(
                  color: purple.withValues(alpha: .065),
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
            ),
          Positioned(
            left: 224,
            top: 40,
            child: Container(
              width: 198,
              height: 162,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: purple.withValues(alpha: .13),
              ),
              child: Column(
                children: [
                  Container(
                    height: 32,
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 14),
                    decoration: BoxDecoration(
                      color: purple.withValues(alpha: .4),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(16),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (int i = 0; i < 3; i++)
                          const Padding(
                            padding: EdgeInsets.all(3),
                            child: Icon(
                              Icons.circle,
                              size: 9,
                              color: Colors.white,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Expanded(
                    child: Center(
                      child: Icon(
                        Icons.block,
                        size: 76,
                        color: Color(0xffd0b4fc),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 148,
            top: 92,
            child: Container(
              width: 94,
              height: 120,
              decoration: BoxDecoration(
                border: Border.all(width: 18, color: const Color(0xff8242ef)),
                borderRadius: BorderRadius.circular(48),
              ),
            ),
          ),
          Positioned(
            left: 120,
            top: 160,
            child: Container(
              width: 150,
              height: 112,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [Color(0xffcdaaff), purple, Color(0xff6021d8)],
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x445734be),
                    blurRadius: 21,
                    offset: Offset(-10, 12),
                  ),
                ],
              ),
              child: Center(
                child: Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    Container(
                      width: 16,
                      height: 52,
                      decoration: BoxDecoration(
                        color: const Color(0xff391696),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    Container(
                      width: 30,
                      height: 30,
                      decoration: const BoxDecoration(
                        color: Color(0xff391696),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
