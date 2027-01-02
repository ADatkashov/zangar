import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'kit.dart';
import 'strings.dart';
import 'v31.dart';

/// Lets screens of the other domain offer «I have a salon code»; absent in builds without Beauty.
class BeautyInviteScope extends InheritedWidget {
  const BeautyInviteScope({super.key, required this.api, required this.isSpecialist, required this.onJoined, required super.child});
  final BeautyProApi api;
  final bool Function() isSpecialist;

  /// Re-reads the memberships after a code was accepted.
  final Future<void> Function() onJoined;

  /// Null when there is nothing to offer: no Beauty, or the account already works in a salon.
  static BeautyInviteScope? offered(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<BeautyInviteScope>();
    return scope == null || scope.isSpecialist() ? null : scope;
  }

  Future<void> open(BuildContext context) => Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => BeautyInviteScreen(api: api, onJoined: onJoined)),
  );

  @override
  bool updateShouldNotify(BeautyInviteScope old) => old.api != api;
}

/// «I have a salon code» on a Home Services screen; empty when there is nothing to offer.
class BeautyInviteButton extends StatelessWidget {
  const BeautyInviteButton({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = BeautyInviteScope.offered(context);
    if (scope == null) return const SizedBox.shrink();
    return TextButton(
      key: const Key('beauty-invite-open'),
      onPressed: () => scope.open(context),
      child: Text(BeautyStrings.of(context)['inviteTitle'], textAlign: TextAlign.center),
    );
  }
}

/// Entering the one-time code a salon gave the specialist (Figma V3.1 `127:204295`). The server also checks the
/// verified phone.
class BeautyInviteScreen extends StatefulWidget {
  const BeautyInviteScreen({super.key, required this.api, required this.onJoined});
  final BeautyProApi api;
  final Future<void> Function() onJoined;

  @override
  State<BeautyInviteScreen> createState() => _BeautyInviteScreenState();
}

class _BeautyInviteScreenState extends State<BeautyInviteScreen> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;
  ProInvitation? _joined;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final code = _code.text.trim();
    if (code.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final joined = await widget.api.acceptInvite(code);
      await widget.onJoined();
      if (mounted) setState(() => _joined = joined);
    } on BeautyException catch (e) {
      if (mounted) setState(() => _error = e.offline ? 'offline' : e.code);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final joined = _joined;
    return BeautyV31Page(
      title: s['inviteScreenTitle'],
      bottom: joined == null
          ? ZV31Button(key: const Key('invite-send'), label: s['inviteSend'], loading: _busy, onPressed: _submit)
          : ZV31Button(label: s['done'], onPressed: () => Navigator.of(context).pop()),
      body: Builder(builder: _body),
    );
  }

  Widget _body(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZV31.of(context);
    const padding = EdgeInsets.fromLTRB(20, 8, 20, 24);
    final joined = _joined;
    if (joined != null) {
      return BeautyList(
        padding: padding,
        children: [
          ZV31ListRow(
            key: const Key('invite-done'),
            icon: ZV31Glyph.checkCircle,
            title: s['inviteDone'].replaceAll('{s}', joined.partnerName),
            subtitle: s[joined.roleGranted ? 'inviteSwitch' : 'inviteRolePending'],
          ),
        ],
      );
    }
    final error = _error;
    return BeautyList(
      padding: padding,
      children: [
        Text(s['inviteHint'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
        const SizedBox(height: 8),
        // The server ignores case, spaces and hyphens; this keyboard keeps autocorrect off the code.
        ZV31Input(
          label: s['inviteCode'],
          fieldKey: const Key('invite-code'),
          controller: _code,
          maxLength: 40,
          keyboardType: TextInputType.visiblePassword,
          textInputAction: TextInputAction.done,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        if (error != null) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: error == 'invite_invalid'
                ? ZV31Banner(tone: ZV31Tone.danger, title: s['inviteBadTitle'], text: s['inviteBadBody'])
                : ZV31Banner(tone: ZV31Tone.danger, text: s.error(error)),
          ),
        ],
      ],
    );
  }
}
