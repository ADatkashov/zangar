import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';

/// «31.12.2026», as on BZ-V3-162.
String _date(DateTime d) => '${'${d.day}'.padLeft(2, '0')}.${'${d.month}'.padLeft(2, '0')}.${d.year}';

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
  bool _busy = false;

  /// The code opens on its own screen; the specialist is re-read after it closes.
  Future<void> _issue() async {
    setState(() => _busy = true);
    Invite? invite;
    await beautyRun(context, () async => invite = await widget.api.invite(widget.specialist.id));
    if (!mounted) return;
    setState(() => _busy = false);
    if (invite == null) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => InviteScreen(api: widget.api, specialistId: widget.specialist.id, invite: invite!)));
    widget.changed();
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
    if (m.linked) {
      return OutlinedButton(key: const Key('unlink'), onPressed: _unlink, child: Text(s['unlink']));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [
      if (m.invited)
        Text('${s['validUntil']} ${_date(m.inviteExpiresAt!)}',
            textAlign: TextAlign.center, style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted)),
      FilledButton(key: const Key('make-invite'), onPressed: _busy ? null : _issue, child: Text(s['makeCode'])),
      if (m.invited) TextButton(key: const Key('revoke-invite'), onPressed: _revoke, child: Text(s['revoke'])),
    ]);
  }
}

/// The single-use code. It is returned once, so it lives only as long as this screen.
class InviteScreen extends StatelessWidget {
  const InviteScreen({super.key, required this.api, required this.specialistId, required this.invite});
  final BeautyApi api;
  final String specialistId;
  final Invite invite;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZV31.of(context);
    return BeautyPage(
      title: s['invitation'],
      bottom: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [
        FilledButton.icon(
          key: const Key('copy-invite'),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: invite.code));
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['copied'])));
          },
          icon: const ZV31Icon(ZV31Glyph.copy, size: 20),
          label: Text(s['copy']),
        ),
        TextButton(
          key: const Key('revoke-invite'),
          onPressed: () async {
            if (await beautyRun(context, () => api.revokeInvite(specialistId)) && context.mounted) {
              Navigator.of(context).pop();
            }
          },
          child: Text(s['revoke']),
        ),
      ]),
      body: BeautyList(children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusCard)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
            SelectableText(invite.code,
                key: const Key('invite-code'),
                textAlign: TextAlign.center,
                style: ZV31Text.headline.copyWith(color: z.ink)),
            Text(s['codeOnce'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ]),
        ),
        Text(s['codeHint'], style: ZV31Text.body.copyWith(color: z.ink)),
        Row(children: [
          Expanded(child: Text(s['validUntil'], style: ZV31Text.body.copyWith(color: z.inkMuted))),
          Text(_date(invite.expiresAt),
              style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
        ]),
      ]),
    );
  }
}
