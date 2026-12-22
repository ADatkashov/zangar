import 'package:material_ui/material_ui.dart';

/// Pushes [builder] as a route called [name] unless the screen on top already is that route, so a repeated entry
/// (a push notification tapped twice, a double tap) never stacks identical screens. Returns whether a route was pushed.
bool pushOnce(NavigatorState nav, String name, WidgetBuilder builder) {
  Route<dynamic>? top;
  nav.popUntil((r) {
    top = r;
    return true;
  });
  if (top?.settings.name == name) return false;
  nav.push(MaterialPageRoute<void>(settings: RouteSettings(name: name), builder: builder));
  return true;
}
