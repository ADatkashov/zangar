import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'beauty_store.dart';
import 'beauty_text.dart';
import 'beauty_ui.dart';

/// Accepting a salon's one-time specialist invite code (decision D1).
class InviteScreen extends StatefulWidget {
  const InviteScreen({super.key, required this.store});
  final BeautyStore store;

  @override
  State<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends State<InviteScreen> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;
  InviteResult? _result;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final code = _code.text.trim();
    if (code.isEmpty || _busy) return;
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.store.api.acceptInvite(code);
      if (mounted) setState(() => _result = result);
    } on BeautyException catch (e) {
      if (mounted) setState(() => _error = errorText(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final result = _result;
    return BeautyPage(
      bottom: (context) => result != null
          ? null
          : BeautyDock(child: BeautyButton(key: const Key('invite-send'), label: s['beInviteSend'], busy: _busy, onPressed: _code.text.trim().isEmpty ? null : _send)),
      builder: (context) {
        final z = ZV31.of(context);
        return Column(children: [
          beautyAppBar(context, s['beInvite'], s['detailsBack']),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
              if (result != null)
                BeautyMessage(
                  key: const Key('invite-done'),
                  icon: Icons.verified_outlined,
                  title: s['beInviteDone'].replaceAll('{s}', result.salonName),
                  body: '${result.specialistName}\n${s[switch (result.proRole) { 'granted' => 'beInviteGranted', 'pending' => 'beInvitePending', _ => 'beInviteNoPro' }]}',
                )
              else ...[
                // 127:105039: a large round picture (a glyph, the 3D art is not shipped), title and one note.
                Center(
                  child: Container(
                    width: 188,
                    height: 188,
                    decoration: BoxDecoration(color: z.primarySoft, shape: BoxShape.circle),
                    child: Icon(Icons.lock_outline_rounded, color: z.primary, size: 80),
                  ),
                ),
                const SizedBox(height: 12),
                Semantics(header: true, child: Text(s['beInviteSub'], textAlign: TextAlign.center, style: ZV31Text.title.copyWith(color: z.ink))),
                const SizedBox(height: 12),
                Text(s['beInviteNote'], textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.inkMuted)),
                const SizedBox(height: 16),
                Text(s['beInviteField'], style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
                const SizedBox(height: 6),
                TextField(
                  key: const Key('invite-code'),
                  controller: _code,
                  autocorrect: false,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [LengthLimitingTextInputFormatter(40)],
                  onChanged: (_) => setState(() => _error = null),
                  onSubmitted: (_) => _send(),
                  style: ZV31Text.section.copyWith(color: z.ink),
                  decoration: InputDecoration(errorText: _error, errorMaxLines: 3),
                ),
              ],
            ]),
          ),
        ]);
      },
    );
  }
}
