import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// V3.1 state page (account states, frames 127:203775–203862, and the load states of section 12): a soft circle with a line
/// icon, title, body and [extras] centred in the free space; [bottom] stays at the foot of the screen. Scrolls when the
/// text is large. Where the app has no asset for a frame's 3D artwork, the circle carries the icon of the same subject.
class ProAccountPage extends StatelessWidget {
  const ProAccountPage({
    super.key,
    required this.icon,
    this.art,
    required this.title,
    required this.body,
    this.extras = const [],
    this.bottom = const [],
    this.onRefresh,
  });

  final IconData icon;

  /// The frame's artwork, drawn instead of the icon where the app has it.
  final Widget? art;
  final String title;
  final String body;

  /// Under the body, centred with it (an inline retry, an info card).
  final List<Widget> extras;

  /// The actions at the foot of the screen.
  final List<Widget> bottom;

  /// Pull to re-read the state, where the frame draws no button for it.
  final RefreshCallback? onRefresh;

  Widget _refreshable(Widget page) => switch (onRefresh) {
    final refresh? => RefreshIndicator(onRefresh: refresh, child: page),
    null => page,
  };

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => _refreshable(SingleChildScrollView(
            physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: IntrinsicHeight(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Spacer(),
                      Center(child: ExcludeSemantics(child: art ?? ProStateArt(icon))),
                      const SizedBox(height: 32),
                      Semantics(
                        header: true,
                        child: Text(title, textAlign: TextAlign.center, style: ZV31Text.section.copyWith(color: z.ink)),
                      ),
                      const SizedBox(height: ZSpace.sm),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
                        child: Text(body, textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.muted)),
                      ),
                      ...extras,
                      const Spacer(),
                      if (bottom.isNotEmpty) const SizedBox(height: ZSpace.lg),
                      ...bottom,
                    ],
                  ),
                ),
              ),
            ),
          )),
        ),
      ),
    );
  }
}

/// The soft double circle of a state page with a line icon in it.
class ProStateArt extends StatelessWidget {
  const ProStateArt(this.icon, {super.key});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      width: 188,
      height: 188,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: z.primaryContainer.withValues(alpha: .5), shape: BoxShape.circle),
      child: Container(
        width: 128,
        height: 128,
        decoration: BoxDecoration(color: z.primaryContainer, shape: BoxShape.circle),
        child: Icon(icon, size: 56, color: z.primary),
      ),
    );
  }
}
