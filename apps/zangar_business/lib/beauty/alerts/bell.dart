import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

import '../beauty_strings.dart';
import '../beauty_v2.dart';
import 'notifications_screen.dart';

/// The header bell with the unread dot. A feed that does not load leaves a plain bell.
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key, required this.api});
  final BeautyApi api;

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final feed = await widget.api.notifications();
      if (mounted) setState(() => _unread = feed.unread);
    } on BeautyException {
      // The feed screen reports the failure.
    }
  }

  @override
  Widget build(BuildContext context) => SoftIconButton(
        key: const Key('bell'),
        icon: Icons.notifications_none,
        tooltip: BeautyStrings.of(context)['notifications'],
        onPressed: () async {
          await Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => SalonNotificationsScreen(api: widget.api)));
          await _load();
        },
        badge: Badge(
          key: const Key('bell-badge'),
          isLabelVisible: _unread > 0,
          label: Text('$_unread'),
          child: const Icon(Icons.notifications_none),
        ),
      );
}
