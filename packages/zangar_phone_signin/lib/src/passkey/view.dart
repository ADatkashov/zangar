import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'passkeys.dart';
import 'strings.dart';

/// Makes the app's [Passkeys] reachable by any screen; install it in `MaterialApp.builder`.
class PasskeyScope extends InheritedWidget {
  const PasskeyScope({super.key, required this.passkeys, required super.child});
  final Passkeys passkeys;

  static Passkeys? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PasskeyScope>()?.passkeys;

  @override
  bool updateShouldNotify(PasskeyScope oldWidget) => oldWidget.passkeys != passkeys;
}

/// «Добавлен 05.12.2026» in the app's language.
String passkeyAddedOn(BuildContext context, DateTime at) {
  final d = at.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  return passkeyText(context, 'addedOn').replaceAll('{d}', '${two(d.day)}.${two(d.month)}.${d.year}');
}

/// Asks before removing: true when the user confirmed.
Future<bool> confirmPasskeyRemoval(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(passkeyText(context, 'removeTitle')),
      content: Text(passkeyText(context, 'removeBody')),
      actions: [
        TextButton(key: const Key('passkey-remove-cancel'), onPressed: () => Navigator.of(dialog).pop(false), child: Text(passkeyText(context, 'cancel'))),
        FilledButton(key: const Key('passkey-remove-confirm'), onPressed: () => Navigator.of(dialog).pop(true), child: Text(passkeyText(context, 'remove'))),
      ],
    ),
  );
  return ok == true;
}

/// Body of «Profile → Security → Passkey»: the account's passkeys, add and remove. The app supplies the screen chrome.
class PasskeysView extends StatefulWidget {
  const PasskeysView({super.key, required this.passkeys});
  final Passkeys passkeys;

  @override
  State<PasskeysView> createState() => _PasskeysViewState();
}

class _PasskeysViewState extends State<PasskeysView> {
  late final PasskeysController _c = PasskeysController(widget.passkeys);

  @override
  void initState() {
    super.initState();
    _c.addListener(() => setState(() {}));
    _c.load();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _remove(Passkey key) async {
    if (await confirmPasskeyRemoval(context) && mounted) await _c.remove(key.id);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final z = ZangarColors.of(context);
    String text(String key) => passkeyText(context, key);
    if (_c.loading) return const Center(key: Key('passkey-loading'), child: CircularProgressIndicator());
    if (_c.unavailable || _c.loadFailed) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(ZSpace.lg),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(_c.unavailable ? Icons.lock_outline : Icons.cloud_off_outlined, size: 56, color: z.muted),
            const SizedBox(height: ZSpace.md),
            Text(text(_c.unavailable ? 'unavailable' : 'loadFailed'), key: Key(_c.unavailable ? 'passkey-unavailable' : 'passkey-load-failed'), textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
            if (_c.loadFailed) TextButton(key: const Key('passkey-retry'), onPressed: _c.load, child: Text(text('retry'))),
          ]),
        ),
      );
    }
    Widget tinted(Widget child) => Container(
          padding: const EdgeInsets.all(ZSpace.md),
          decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(16)),
          child: child,
        );
    final onTint = theme.textTheme.bodyMedium?.copyWith(color: z.onPrimaryContainer);
    final notice = _c.notice;
    return ListView(
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        tinted(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.fingerprint, size: 40, color: z.onPrimaryContainer),
          const SizedBox(width: ZSpace.sm),
          Expanded(child: Text(text('lead'), style: onTint)),
        ])),
        const SizedBox(height: ZSpace.md),
        ZCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_c.items.isEmpty)
              Text(text('none'), key: const Key('passkey-none'), style: theme.textTheme.bodyLarge?.copyWith(color: z.muted))
            else ...[
              Row(children: [
                Expanded(child: Text(text('mine'), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
                Text('${_c.items.length}', key: const Key('passkey-count'), style: theme.textTheme.titleMedium?.copyWith(color: z.muted)),
              ]),
              for (final key in _c.items)
                ListTile(
                  key: Key('passkey-${key.id}'),
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.key_outlined, color: z.primary),
                  title: Text(key.label.isEmpty ? text('title') : key.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: key.createdAt == null ? null : Text(passkeyAddedOn(context, key.createdAt!)),
                  trailing: IconButton(
                    key: Key('passkey-remove-${key.id}'),
                    tooltip: text('remove'),
                    onPressed: _c.acting ? null : () => _remove(key),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ),
            ],
          ]),
        ),
        const SizedBox(height: ZSpace.md),
        if (notice != null) ...[
          Semantics(liveRegion: true, child: Text(text(notice.name), key: const Key('passkey-message'), textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: notice == PasskeyNotice.added ? z.primary : z.danger))),
          const SizedBox(height: ZSpace.sm),
        ],
        if (_c.supported)
          FilledButton.icon(
            key: const Key('passkey-add'),
            onPressed: _c.acting ? null : _c.add,
            icon: _c.acting ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.add),
            label: Text(text('add')),
          )
        else
          Text(text('unsupported'), key: const Key('passkey-unsupported'), textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: z.muted)),
        const SizedBox(height: ZSpace.md),
        tinted(Text(text('note'), style: onTint)),
      ],
    );
  }
}
