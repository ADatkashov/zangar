import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_push/zangar_push.dart';

import '../../shell/ref_card.dart';
import '../beauty_strings.dart';

/// Salon push on this phone: nothing in a build without push, a button until permitted, then the server switch.
class BeautyPushSection extends StatefulWidget {
  const BeautyPushSection({super.key, required this.push});
  final PushService push;

  @override
  State<BeautyPushSection> createState() => _BeautyPushSectionState();
}

class _BeautyPushSectionState extends State<BeautyPushSection> {
  bool? _enabled;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    widget.push.statusChanges.addListener(_status);
    _status();
  }

  @override
  void dispose() {
    widget.push.statusChanges.removeListener(_status);
    super.dispose();
  }

  void _status() {
    if (widget.push.status == PushStatus.registered && _enabled == null) unawaited(_read());
    if (mounted) setState(() {});
  }

  Future<void> _read() async {
    try {
      final value = await widget.push.loadPushEnabled();
      if (mounted) setState(() => _enabled = value);
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _set(bool value) async {
    setState(() => _failed = false);
    try {
      await widget.push.setPushEnabled(value);
      if (mounted) setState(() => _enabled = value);
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final status = widget.push.status;
    if (status == PushStatus.disabled || status == PushStatus.idle) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: ZSpace.lg),
      child: RefCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (status == PushStatus.registered)
            SwitchListTile(
              key: const Key('salon-push'),
              contentPadding: EdgeInsets.zero,
              title: Text(s['pushTitle']),
              value: _enabled ?? false,
              onChanged: _enabled == null ? null : _set,
            )
          else ...[
            Text(s['pushTitle'], style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: ZSpace.sm),
            if (status == PushStatus.forbidden)
              Text(s['pushRefused'])
            else
              FilledButton(key: const Key('salon-push-enable'), onPressed: widget.push.enableOnDevice, child: Text(s['pushEnable'])),
          ],
          if (_failed) Text(s['pushFailed'], style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ]),
      ),
    );
  }
}
