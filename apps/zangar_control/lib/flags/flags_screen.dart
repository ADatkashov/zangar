import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/localization/settings_v31_loc.dart';
import '../ui/settings/v31_parts.dart';
import '../ui/strings.dart';
import 'flags_api.dart';
import 'platform_flags.dart';

/// Feature Flags of Design V2: one card per flag the service returns, with an audited switch for operators who manage
/// administrators (the service itself only checks the Control role and audience).
class FlagsScreen extends StatelessWidget {
  const FlagsScreen({super.key, required this.flags, required this.canChange, this.cardOnly = false});
  final PlatformFlags flags;
  final bool canChange;

  /// Only the card, for the column beside the shard registry.
  final bool cardOnly;

  Future<void> _change(BuildContext context, String key, String name, bool enabled) async {
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s[enabled ? 'flagEnableTitle' : 'flagDisableTitle']),
        content: Text('$name\n$key\n\n${s['flagChangeNote']}'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(s['cancel'])),
          TextButton(key: const Key('flag-confirm'), onPressed: () => Navigator.of(context).pop(true), child: Text(s['flagConfirm'])),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await flags.set(key, enabled);
    } on BeautyException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(s[e.offline ? 'beautyErrOffline' : 'flagChangeFailed'])));
    }
  }

  @override
  Widget build(BuildContext context) => v31Scope(
    (context) => Material(
      color: ZV31.of(context).bg,
      child: ListenableBuilder(listenable: flags, builder: (context, _) => _view(context)),
    ),
  );

  Widget _view(BuildContext context) {
    final s = Strings.of(context);
    final own = SettingsV31Strings.of(context);
    final items = flags.items;
    if (items == null) {
      if (flags.error == null) return ZV31Skeleton(label: own['flagsTitle'], hero: false);
      return Center(
        child: ZV31State.error(
          key: const Key('flags-error'),
          title: s['flagLoadFailed'],
          action: s['retry'],
          onAction: flags.load,
        ),
      );
    }
    if (items.isEmpty) return Center(child: ZV31State.empty(key: const Key('flags-empty'), title: s['flagEmpty']));
    if (cardOnly) return _card(context, items);
    return ListView(
      key: const Key('flags-list'),
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? ZSpace.md : ZSpace.lg),
      children: [
        Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: _card(context, items),
          ),
        ),
      ],
    );
  }

  Widget _card(BuildContext context, List<PlatformFlag> items) {
    final s = Strings.of(context);
    final own = SettingsV31Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return V31Card(
      title: own['flagsTitle'],
      children: [
        Text(s['flagNote'], style: muted),
        const SizedBox(height: 8),
        for (final flag in items)
          SwitchListTile(
            key: Key('flag-${flag.key}'),
            contentPadding: EdgeInsets.zero,
            title: Text(_name(s, flag.key), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
            subtitle: Text('${flag.key} · ${s[flag.enabled ? 'flagOn' : 'flagOff']}', style: muted),
            value: flag.enabled,
            onChanged: canChange ? (v) => _change(context, flag.key, _name(s, flag.key), v) : null,
          ),
        if (!canChange) Text(s['flagReadOnly'], style: muted),
      ],
    );
  }

  static String _name(Strings s, String key) => switch (key) {
        'beauty.enabled' => s['domainBeauty'],
        'home_services.enabled' => s['domainHomeServices'],
        _ => key,
      };
}
