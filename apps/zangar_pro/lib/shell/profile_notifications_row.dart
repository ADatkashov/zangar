import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_push/zangar_push.dart';

import '../ui/strings.dart';
import 'profile_widgets.dart';

/// 127:203942: the push row says whether push is on. Nothing is said until the server has answered.
class ProfilePushRow extends StatefulWidget {
  const ProfilePushRow({super.key, required this.service, required this.open});

  final PushService service;
  final Future<void> Function() open;

  @override
  State<ProfilePushRow> createState() => _ProfilePushRowState();
}

class _ProfilePushRowState extends State<ProfilePushRow> {
  bool? _on;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final prefs = await widget.service.loadPreferences();
      if (mounted) setState(() => _on = prefs.push && widget.service.status != PushStatus.permissionDenied);
    } on Object {
      if (mounted) setState(() => _on = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ProfileMenuRow(
      icon: Icons.notifications_outlined,
      label: s['pushRow'],
      subtitle: s['pushRowSubtitle'],
      value: switch (_on) { true => s['pushOn'], false => s['pushOff'], null => null },
      onTap: () async {
        await widget.open();
        await _load();
      },
    );
  }
}
