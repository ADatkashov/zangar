import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'platform_flags.dart';

/// Feature Flags of Design V2: one card per flag the service returns, with an audited switch for operators who manage
/// administrators (the service itself only checks the Control role and audience).
class FlagsScreen extends StatelessWidget {
  const FlagsScreen({super.key, required this.flags, required this.canChange});
  final PlatformFlags flags;
  final bool canChange;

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
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: flags,
        builder: (context, _) {
          final s = Strings.of(context);
          final items = flags.items;
          if (items == null) {
            if (flags.error == null) return const Center(child: CircularProgressIndicator());
            return ZStateView(
              key: const Key('flags-error'),
              icon: Icons.cloud_off_outlined,
              title: s['flagLoadFailed'],
              actionLabel: s['retry'],
              onAction: flags.load,
            );
          }
          if (items.isEmpty) return ZStateView(key: const Key('flags-empty'), icon: Icons.flag_outlined, title: s['flagEmpty']);
          final z = ZangarColors.of(context);
          return ListView(
            key: const Key('flags-list'),
            padding: const EdgeInsets.all(ZSpace.md),
            children: [
              Text(s['flagNote'], style: Theme.of(context).textTheme.bodySmall?.copyWith(color: z.muted)),
              const SizedBox(height: ZSpace.sm),
              for (final flag in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: ZSpace.sm),
                  child: ZCard(
                    padding: EdgeInsets.zero,
                    child: SwitchListTile(
                      key: Key('flag-${flag.key}'),
                      secondary: Icon(
                        switch (flag.key) {
                          'beauty.enabled' => Icons.content_cut,
                          'home_services.enabled' => Icons.handyman_outlined,
                          _ => Icons.flag_outlined,
                        },
                        color: z.primary,
                      ),
                      title: Text(_name(s, flag.key), style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${flag.key} · ${s[flag.enabled ? 'flagOn' : 'flagOff']}'),
                      value: flag.enabled,
                      onChanged: canChange ? (v) => _change(context, flag.key, _name(s, flag.key), v) : null,
                    ),
                  ),
                ),
              if (!canChange) Text(s['flagReadOnly'], style: Theme.of(context).textTheme.bodySmall?.copyWith(color: z.muted)),
            ],
          );
        },
      );

  static String _name(Strings s, String key) => switch (key) {
        'beauty.enabled' => s['domainBeauty'],
        'home_services.enabled' => s['domainHomeServices'],
        _ => key,
      };
}
