import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import '../verticals/verticals_api.dart';
import '../verticals/verticals_controller.dart';
import 'word_fit.dart';

/// V3.1 Home directions (127:102912, one direction 127:102836): photo cards with the name at the bottom. The
/// server sends no direction picture, so the card is the plain dark ground the frame's scrim would leave.
class HomeDirections extends StatelessWidget {
  const HomeDirections({super.key, required this.controller, required this.onOpen});

  final VerticalsController controller;
  final ValueChanged<String> onOpen;

  static const _gap = 12.0;
  static const _inset = 16.0;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        // Not told by the server: the direction every build has, with the app's own wording.
        final items = controller.items ?? [Vertical(code: Vertical.homeServices, title: s['verticalHome'], subtitle: s['verticalHomeBody'])];
        if (items.isEmpty) {
          return Text(s['verticalsNone'], key: const Key('verticals-none'), style: ZV31Text.caption.copyWith(color: z.inkMuted));
        }
        return LayoutBuilder(builder: (context, box) {
          final half = (box.maxWidth - _gap) / 2;
          bool fits(Iterable<String> texts, TextStyle style) => widestWord(context, texts, style) <= half - 2 * _inset;
          final paired = items.length > 1 && fits(items.map((v) => v.title), ZV31Text.title) && fits(items.map((v) => v.subtitle), ZV31Text.caption);
          return Wrap(
            spacing: _gap,
            runSpacing: _gap,
            children: [
              for (final v in items)
                SizedBox(width: paired ? half : box.maxWidth, child: _Card(vertical: v, height: items.length > 1 ? 128 : 96, onTap: () => onOpen(v.code))),
            ],
          );
        });
      },
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.vertical, required this.height, required this.onTap});

  final Vertical vertical;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // The same dark ground in both themes: the text on it is white, as on the frame's photo.
    final ground = ZV31.clientLight.inverse;
    final ink = ZV31.clientLight.onInverse;
    return Semantics(
      button: true,
      child: Material(
        color: ground,
        borderRadius: BorderRadius.circular(ZV31.of(context).radiusCard),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('vertical-${vertical.code}'),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height, minWidth: double.infinity),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: HomeDirections._inset, vertical: 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(vertical.title, style: ZV31Text.title.copyWith(color: ink)),
                  Text(vertical.subtitle, style: ZV31Text.caption.copyWith(color: ink)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
