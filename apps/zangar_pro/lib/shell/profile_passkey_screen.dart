import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

import '../ui/pro_palette.dart';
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
      subtitle: s['passkeySubtitle'],
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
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
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: ProPalette.tile(dark), borderRadius: BorderRadius.circular(16)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: z.primary, borderRadius: BorderRadius.circular(14)),
                child: Icon(Icons.fingerprint, color: Theme.of(context).colorScheme.onPrimary, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text('Passkey', style: t.titleMedium),
                      if (c.items.isNotEmpty)
                        Container(
                          key: const Key('passkey-active'),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                          decoration: ShapeDecoration(color: z.primary, shape: const StadiumBorder()),
                          child: Text(s['passkeyActive'], style: t.labelMedium?.copyWith(color: Theme.of(context).colorScheme.onPrimary)),
                        ),
                    ]),
                    const SizedBox(height: 2),
                    Text(s['passkeyHeroBody'], style: t.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: ZSpace.md),
        Text(s['passkeyMine'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: ZSpace.sm),
        if (c.items.isEmpty)
          Text(passkeyText(context, 'none'), key: const Key('passkey-none'), style: t.bodyMedium?.copyWith(color: z.muted)),
        for (final key in c.items)
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.sm),
            child: ZCard(
              child: Row(
                key: Key('passkey-${key.id}'),
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: ProPalette.tile(dark), borderRadius: BorderRadius.circular(12)),
                    child: Icon(Icons.smartphone_outlined, color: z.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(key.label.isEmpty ? 'Passkey' : key.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w700)),
                      if (key.createdAt case final at?) Text(passkeyAddedOn(context, at), style: t.bodyMedium?.copyWith(color: z.muted)),
                    ]),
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
            ),
          ),
        if (notice != null) ...[
          Semantics(liveRegion: true, child: Text(passkeyText(context, notice.name), key: const Key('passkey-message'), textAlign: TextAlign.center, style: t.bodyMedium?.copyWith(color: notice == PasskeyNotice.added ? z.primary : z.danger))),
          const SizedBox(height: ZSpace.sm),
        ],
        if (c.supported)
          ZCard(
            child: InkWell(
              key: const Key('passkey-add'),
              borderRadius: BorderRadius.circular(16),
              onTap: c.acting ? null : c.add,
              child: Row(children: [
                SizedBox.square(
                  dimension: 40,
                  child: c.acting ? const Center(child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))) : Icon(Icons.add_circle_outline, color: z.primary, size: 30),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(passkeyText(context, 'add'), style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w700, color: z.primary))),
              ]),
            ),
          )
        else
          Text(passkeyText(context, 'unsupported'), key: const Key('passkey-unsupported'), style: t.bodyMedium?.copyWith(color: z.muted)),
        const SizedBox(height: ZSpace.md),
        TintedNote(title: s['passkeyHowTitle'], body: s['passkeyBody']),
      ],
    );
  }
}

/// The shield note closing refs 74 and 75: tinted card, icon disc, title and text.
class TintedNote extends StatelessWidget {
  const TintedNote({super.key, required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: ProPalette.tile(dark), borderRadius: BorderRadius.circular(16)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(radius: 20, backgroundColor: z.card, child: Icon(Icons.verified_user_outlined, color: z.primary)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: ZSpace.xs),
                Text(body, style: t.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
