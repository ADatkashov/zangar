import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'pro_palette.dart';

/// Full-screen layout shared by the account-state references (5 waiting for the company, 8 restricted,
/// 9 deactivated): brand header on top, scrolling story (illustration, big title, body, extras) and a
/// bottom area pinned to the safe area (help card / support button). No shell chrome: these accounts have
/// nothing else to open, so the app bar and the tab bar are hidden by the shell while the state shows.
class ProAccountPage extends StatelessWidget {
  const ProAccountPage({
    super.key,
    required this.header,
    required this.illustration,
    required this.title,
    required this.body,
    this.extras = const [],
    this.bottom = const [],
    this.topInset = 0,
  });

  final Widget header;
  final Widget illustration;
  final String title;
  final String body;

  /// Between the body and the pinned bottom area (spinner, note, invite button).
  final List<Widget> extras;

  /// Pinned bottom area (card + button).
  final List<Widget> bottom;

  /// Extra space above the header for references that start lower.
  final double topInset;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return Container(
      color: dark ? Theme.of(context).scaffoldBackgroundColor : ProPalette.page,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: IntrinsicHeight(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(26, 34 + topInset, 26, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(child: FittedBox(fit: BoxFit.scaleDown, child: header)),
                      const SizedBox(height: 18),
                      Center(child: FittedBox(fit: BoxFit.scaleDown, child: ExcludeSemantics(child: illustration))),
                      const SizedBox(height: 14),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: zV31FontFamily,
                          fontSize: 34,
                          height: 1.14,
                          fontWeight: FontWeight.w800,
                          color: z.ink,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Text(
                          body,
                          textAlign: TextAlign.center,
                          style: t.bodyLarge?.copyWith(fontSize: 18, height: 1.3, color: z.ink.withValues(alpha: 0.86)),
                        ),
                      ),
                      ...extras,
                      const Spacer(),
                      if (bottom.isNotEmpty) const SizedBox(height: 18),
                      ...bottom,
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
