import 'package:flutter/widgets.dart';

import 'api/chat_api.dart';
import 'cache/chat_cache.dart';
import 'presence.dart';

/// Push action of a new chat message (`PushTemplates.order_message`).
const orderMessageAction = 'order_message';

/// One per app.
class ChatServices {
  ChatServices({required this.api, required this.cache});

  final ChatApi api;
  final ChatCache cache;
  final ChatPresence presence = ChatPresence();

  final _changes = ValueNotifier<int>(0);

  /// Raised by [poke]: something arrived outside the realtime channel (a push), re-read what is shown.
  Listenable get changes => _changes;
  void poke() => _changes.value++;

  /// Sign-out or another account.
  Future<void> clear() => cache.clear();

  /// Whether a foreground notification would only repeat what is on the screen.
  bool suppresses(String action, String? bookingId) => action == orderMessageAction && presence.isShowing(bookingId);

  /// The name of the chat route of an order: the same chat is never stacked twice.
  static String routeName(String bookingId) => 'chat:$bookingId';
}

/// Put it above the navigator. Without it the chat entry points are hidden.
class ChatScope extends InheritedWidget {
  const ChatScope({super.key, required this.services, required super.child});

  final ChatServices? services;

  static ChatServices? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ChatScope>()?.services;

  @override
  bool updateShouldNotify(ChatScope old) => old.services != services;
}
