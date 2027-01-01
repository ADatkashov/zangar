import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_strings.dart';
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
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return IconButton(
      key: const Key('bell'),
      tooltip: _unread > 0
          ? '${BeautyStrings.of(context)['notifications']}: $_unread'
          : BeautyStrings.of(context)['notifications'],
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      onPressed: () async {
        await Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => SalonNotificationsScreen(api: widget.api)));
        await _load();
      },
      icon: Badge(
        key: const Key('bell-badge'),
        isLabelVisible: _unread > 0,
        smallSize: 8,
        backgroundColor: z.accent,
        child: ZV31Icon(ZV31Glyph.bell, size: 24, color: z.ink),
      ),
    );
  }
}
