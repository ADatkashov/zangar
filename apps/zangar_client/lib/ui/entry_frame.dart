import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart' show AccountTheme;

/// Frame of the V3.1 entry screens (page "V3.1 — Client"): a bar with the back arrow and an optional centred
/// title, a scrolling body and a footer that sits at the bottom while there is room for it.
class EntryFrame extends StatelessWidget {
  const EntryFrame({super.key, required this.children, this.footer = const [], this.title, this.backKey, this.backLabel, this.onBack, this.trailing, this.bodyKey});

  /// Body and footer are built under the V3.1 theme, so they may read `ZV31.of`.
  final List<Widget> Function(BuildContext) children;
  final List<Widget> footer;
  final String? title;
  final Key? backKey;
  final String? backLabel;

  /// Null hides the back arrow.
  final VoidCallback? onBack;
  final Widget? trailing;
  final Key? bodyKey;

  Widget _bar(BuildContext context) {
    final z = ZV31.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(children: [
          if (onBack != null) ZV31IconButton(key: backKey, glyph: ZV31Glyph.arrowLeft, label: backLabel!, onPressed: onBack) else const SizedBox(width: 48),
          Expanded(
            child: title == null
                ? const SizedBox.shrink()
                : MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.4,
                    child: Semantics(header: true, child: Text(title!, textAlign: TextAlign.center, style: ZV31Text.subtitle.copyWith(color: z.ink))),
                  ),
          ),
          trailing ?? const SizedBox(width: 48),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AccountTheme(
        builder: (context) => Scaffold(
          body: SafeArea(
            child: Column(children: [
              _bar(context),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    key: bodyKey,
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: 420, minHeight: (box.maxHeight - 20).clamp(0.0, double.infinity)),
                        child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Builder(builder: (context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children(context))),
                          if (footer.isNotEmpty)
                            Padding(padding: const EdgeInsets.only(top: 16), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: footer)),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
}

/// A caption over a field, as the V3.1 forms draw it.
class EntryLabelled extends StatelessWidget {
  const EntryLabelled({super.key, required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ExcludeSemantics(child: Text(label, style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted))),
          const SizedBox(height: 6),
          Semantics(label: label, child: child),
        ]),
      );
}
