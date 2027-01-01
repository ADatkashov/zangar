import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';

/// V3.1 «Открыть в навигаторе», pinned under the route map.
class BuildRouteBar extends StatelessWidget {
  const BuildRouteBar({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    key: const Key('route-start'),
    onPressed: onPressed,
    icon: ZV31Icon(ZV31Glyph.mapPin, size: 20, color: ZV31.of(context).onPrimary),
    label: Text(Strings.of(context)['buildRoute'], textAlign: TextAlign.center),
  );
}
