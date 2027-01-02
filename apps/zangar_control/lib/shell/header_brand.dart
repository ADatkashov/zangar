import 'package:material_ui/material_ui.dart';

import '../notifications/control_notifications_api.dart';
import '../ui/strings.dart';
import 'package:zangar_design/zangar_design.dart';

/// The bell of the V3.1 bars, with the accent dot while the operator has unread alerts.
class NotificationsBell extends StatefulWidget {
  const NotificationsBell({super.key, required this.onPressed, this.feed, this.readAgain});
  final VoidCallback onPressed;

  /// Without it no dot is shown.
  final ControlNotificationsApi? feed;

  /// The unread count is read again when this changes (the shell passes the open section).
  final Object? readAgain;

  @override
  State<NotificationsBell> createState() => _NotificationsBellState();
}

class _NotificationsBellState extends State<NotificationsBell> {
  bool _unread = false;

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(NotificationsBell old) {
    super.didUpdateWidget(old);
    if (old.readAgain != widget.readAgain) _read();
  }

  Future<void> _read() async {
    final api = widget.feed;
    if (api == null) return;
    try {
      final unread = (await api.notifications()).unread > 0;
      if (mounted) setState(() => _unread = unread);
    } on Object {
      // No answer is no claim: the dot stays as it was.
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Theme(
      data: zangarV31Theme(ZV31Family.work, Theme.of(context).brightness),
      child: ZV31IconButton(
        glyph: ZV31Glyph.bell,
        label: s[_unread ? 'bellUnread' : 'tabNotifications'],
        badge: _unread,
        onPressed: widget.onPressed,
      ),
    );
  }
}
