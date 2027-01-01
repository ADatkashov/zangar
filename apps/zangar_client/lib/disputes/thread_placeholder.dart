import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';

/// Not found and failed states of a thread.
class ThreadPlaceholder extends StatelessWidget {
  const ThreadPlaceholder({super.key, required this.text, required this.textKey, this.onRetry});
  final String text;
  final Key textKey;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Center(
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (onRetry == null)
            ZV31State.empty(key: textKey, title: text, glyph: ZV31Glyph.search)
          else
            ZV31State.error(key: textKey, title: text),
          if (onRetry != null) ZV31Button(key: const Key('thread-retry'), label: s['retry'], medium: true, expand: false, onPressed: onRetry),
        ]),
      ),
    );
  }
}
