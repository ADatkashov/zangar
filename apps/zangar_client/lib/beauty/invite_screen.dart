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
    final c = ZHomeColors.of(context);
    final result = _result;
    return BeautyPage(
      builder: (context) {
        final u = context.hpx;
        return ListView(children: [
          ZCheckoutHeader(title: s['beInvite'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
          if (result != null)
            BeautyMessage(
              key: const Key('invite-done'),
              icon: Icons.verified_outlined,
              title: s['beInviteDone'].replaceAll('{s}', result.salonName),
              body: '${result.specialistName}\n${s[switch (result.proRole) { 'granted' => 'beInviteGranted', 'pending' => 'beInvitePending', _ => 'beInviteNoPro' }]}',
            )
          else
            Padding(
              padding: EdgeInsets.all(u(37)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s['beInviteSub'], style: zHomeText(size: u(28), color: c.hint, height: 1.35)),
                SizedBox(height: u(28)),
                TextField(
                  key: const Key('invite-code'),
                  controller: _code,
                  autocorrect: false,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [LengthLimitingTextInputFormatter(40)],
                  onChanged: (_) => setState(() => _error = null),
                  onSubmitted: (_) => _send(),
                  style: zHomeText(size: u(36), weight: FontWeight.w700, color: c.ink),
                  decoration: InputDecoration(labelText: s['beInviteField'], errorText: _error, errorMaxLines: 3, border: OutlineInputBorder(borderRadius: BorderRadius.circular(u(28)))),
                ),
                SizedBox(height: u(28)),
                BeautyButton(key: const Key('invite-send'), label: s['beInviteSend'], busy: _busy, onPressed: _code.text.trim().isEmpty ? null : _send),
              ]),
            ),
        ]);
      },
    );
  }
}
