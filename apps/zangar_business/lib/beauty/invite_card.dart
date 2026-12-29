import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/ref_card.dart';
import 'beauty_kit.dart';
import 'beauty_strings.dart';

/// Account linking: issue the single-use code, revoke it, or unlink a linked account.
/// The code is returned once, so it stays on screen only while this card lives.
class InviteCard extends StatefulWidget {
  const InviteCard({super.key, required this.api, required this.specialist, required this.changed});
  final BeautyApi api;
  final Specialist specialist;
  final VoidCallback changed;

  @override
  State<InviteCard> createState() => _InviteCardState();
}

class _InviteCardState extends State<InviteCard> {
  Invite? _invite;
  bool _busy = false;

  Future<void> _issue() async {
    setState(() => _busy = true);
    Invite? invite;
    await beautyRun(context, () async => invite = await widget.api.invite(widget.specialist.id));
    if (mounted) {
      setState(() {
        _invite = invite;
        _busy = false;
      });
    }
  }

  Future<void> _revoke() async {
    if (await beautyRun(context, () => widget.api.revokeInvite(widget.specialist.id)) && mounted) widget.changed();
  }

  Future<void> _unlink() async {
    final s = BeautyStrings.of(context);
    if (!await beautyConfirm(context, title: s['unlinkAsk'], body: widget.specialist.name, action: s['unlink'])) return;
    if (!mounted) return;
    if (await beautyRun(context, () => widget.api.unlinkAccount(widget.specialist.id)) && mounted) widget.changed();
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final m = widget.specialist;
    final t = Theme.of(context).textTheme;
    final invite = _invite;
    if (m.linked) {
      return OutlinedButton(key: const Key('unlink'), onPressed: _unlink, child: Text(s['unlink']));
    }
    return RefCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s['inviteCode'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: ZSpace.sm),
        if (invite != null) ...[
          SelectableText(invite.code,
              key: const Key('invite-code'),
              textAlign: TextAlign.center,
              style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 2)),
          Text('${s['validUntil']} ${day(context, invite.expiresAt)}, ${clock(invite.expiresAt)}', textAlign: TextAlign.center),
          const SizedBox(height: ZSpace.sm),
          Text(s['codeHint'], style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: invite.code));
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['copied'])));
            },
            icon: const Icon(Icons.copy),
            label: Text(s['copy']),
          ),
        ] else ...[
          if (m.invited) ...[
            Text('${s['validUntil']} ${day(context, m.inviteExpiresAt!)}'),
            const SizedBox(height: ZSpace.sm),
          ],
          FilledButton(key: const Key('make-invite'), onPressed: _busy ? null : _issue, child: Text(s['makeCode'])),
        ],
        if (invite != null || m.invited) TextButton(key: const Key('revoke-invite'), onPressed: _revoke, child: Text(s['revoke'])),
      ]),
    );
  }
}
