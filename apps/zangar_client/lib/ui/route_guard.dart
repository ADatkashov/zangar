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

/// Closes [route] after its work is done: popped when it is on top, removed from under a screen opened meanwhile, left
/// alone when the user has already closed it.
void closeRoute(NavigatorState navigator, ModalRoute<Object?>? route) {
  if (route == null || !route.isActive) return;
  route.isCurrent ? navigator.pop() : navigator.removeRoute(route);
}
