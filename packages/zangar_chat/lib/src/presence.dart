/// Which order's chat is on the screen right now, so its push notification is not shown on top of it.
class ChatPresence {
  final _visible = <Object, String>{};

  void show(Object screen, String bookingId) => _visible[screen] = bookingId;
  void hide(Object screen) => _visible.remove(screen);

  bool isShowing(String? bookingId) => bookingId != null && _visible.containsValue(bookingId);
}
