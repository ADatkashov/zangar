import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

import '../ui/strings.dart';
import 'profile_green_scaffold.dart';

/// Ref 74: the account's passkeys from Identity — state hero, key cards, «Добавить Passkey» and how it works. The mock's
/// «Основной» badge and «Этот телефон» mark are absent: a passkey carries only its name and the day it was added.
class ProfilePasskeyScreen extends StatefulWidget {
  const ProfilePasskeyScreen({super.key});

  @override
  State<ProfilePasskeyScreen> createState() => _ProfilePasskeyScreenState();
}

class _ProfilePasskeyScreenState extends State<ProfilePasskeyScreen> {
  PasskeysController? _c;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final passkeys = PasskeyScope.maybeOf(context);
    if (_c == null && passkeys != null) {
      _c = PasskeysController(passkeys)
        ..addListener(() => setState(() {}))
        ..load();
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ProfileGreenScaffold(
      title: s['passkeyTitle'],
      body: _body(context),
      bottom: _addButton(context),
    );
  }

  /// «Добавить Passkey» docked at the foot, once the list has loaded and the device can create one.
  Widget? _addButton(BuildContext context) {
    final c = _c;
    if (c == null || c.unavailable || c.loading || c.loadFailed || !c.supported) return null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, ZSpace.sm, 20, 12),
      child: FilledButton(
        key: const Key('passkey-add'),
        onPressed: c.acting ? null : c.add,
        child: c.acting
            ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
            : Text(passkeyText(context, 'add'), textAlign: TextAlign.center),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final c = _c;
    if (c == null || c.unavailable) {
      return Center(key: const Key('passkey-unavailable'), child: Padding(padding: const EdgeInsets.all(ZSpace.lg), child: Text(passkeyText(context, 'unavailable'), textAlign: TextAlign.center)));
    }
    if (c.loading) return const Center(key: Key('passkey-loading'), child: CircularProgressIndicator());
    if (c.loadFailed) {
      return Center(
        key: const Key('passkey-load-failed'),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(passkeyText(context, 'loadFailed'), textAlign: TextAlign.center),
          TextButton(key: const Key('passkey-retry'), onPressed: c.load, child: Text(passkeyText(context, 'retry'))),
        ]),
      );
    }
    final notice = c.notice;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, ZSpace.md),
          child: Text(s['passkeyBody'], style: ZV31Text.body.copyWith(color: z.muted)),
        ),
        if (c.items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(passkeyText(context, 'none'), key: const Key('passkey-none'), style: ZV31Text.body.copyWith(color: z.ink)),
          ),
        for (final (i, key) in c.items.indexed) _keyRow(context, c, key, first: i == 0),
        if (notice != null)
          Padding(
            padding: const EdgeInsets.all(20),
            child: Semantics(
              liveRegion: true,
              child: Text(
                passkeyText(context, notice.name),
                key: const Key('passkey-message'),
                style: ZV31Text.body.copyWith(color: notice == PasskeyNotice.added ? z.primary : z.danger),
              ),
            ),
          ),
        if (!c.supported)
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(passkeyText(context, 'unsupported'), key: const Key('passkey-unsupported'), style: ZV31Text.body.copyWith(color: z.muted)),
          ),
      ],
    );
  }

  /// One passkey with its name, the day it was added and the remove action.
  Widget _keyRow(BuildContext context, PasskeysController c, Passkey key, {required bool first}) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final added = key.createdAt;
    return Padding(
      key: Key('passkey-${key.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: ZSpace.sm),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: z.skeleton, borderRadius: BorderRadius.circular(10)),
            child: Icon(Icons.key_outlined, size: 20, color: z.ink),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(key.label.isEmpty ? 'Passkey' : key.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                Text(
                  [s['passkeyActive'], if (added != null) passkeyAddedOn(context, added)].join(' · '),
                  key: first ? const Key('passkey-active') : null,
                  style: ZV31Text.captionStrong.copyWith(color: z.muted),
                ),
              ],
            ),
          ),
          IconButton(
            key: Key('passkey-remove-${key.id}'),
            tooltip: passkeyText(context, 'remove'),
            onPressed: c.acting
                ? null
                : () async {
                    if (await confirmPasskeyRemoval(context) && mounted) await c.remove(key.id);
                  },
            icon: Icon(Icons.delete_outline, color: z.muted),
          ),
        ],
      ),
    );
  }
}
