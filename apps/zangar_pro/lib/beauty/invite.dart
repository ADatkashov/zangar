import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

import 'kit.dart';
import 'strings.dart';
import 'v2.dart';
import 'workspaces.dart';

/// Lets screens of the other domain offer «I have a salon code»; absent in builds without Beauty.
class BeautyInviteScope extends InheritedWidget {
  const BeautyInviteScope({super.key, required this.beauty, required this.onJoined, required super.child});
  final BeautyWorkspace beauty;

  /// Re-reads the memberships after a code was accepted.
  final Future<void> Function() onJoined;

  /// Null when there is nothing to offer: no Beauty, or the account already works in a salon.
  static BeautyInviteScope? offered(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<BeautyInviteScope>();
    return scope == null || scope.beauty.isSpecialist ? null : scope;
  }

  Future<void> open(BuildContext context) => Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => BeautyInviteScreen(beauty: beauty, onJoined: onJoined)),
  );

  @override
  bool updateShouldNotify(BeautyInviteScope old) => old.beauty != beauty;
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

/// Entering the one-time code a salon gave the specialist. The server also checks the verified phone.
class BeautyInviteScreen extends StatefulWidget {
  const BeautyInviteScreen({super.key, required this.beauty, required this.onJoined});
  final BeautyWorkspace beauty;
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
      final joined = await widget.beauty.api.acceptInvite(code);
      await widget.onJoined();
      if (mounted) setState(() => _joined = joined);
    } on BeautyException catch (e) {
      if (mounted) setState(() => _error = e.offline ? 'offline' : e.code);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => BeautyPage(
    title: BeautyStrings.of(context)['inviteTitle'],
    body: Builder(builder: _body),
  );

  Widget _body(BuildContext context) {
    final s = BeautyStrings.of(context);
    final joined = _joined;
    if (joined != null) {
      return BeautyList(
        children: [
          V2Item(
            key: const Key('invite-done'),
            icon: Icons.check,
            title: s['inviteDone'].replaceAll('{s}', joined.partnerName),
            subtitle: s[joined.roleGranted ? 'inviteSwitch' : 'inviteRolePending'],
          ),
          V2Button(label: s['done'], onPressed: () => Navigator.of(context).pop()),
        ],
      );
    }
    final error = _error;
    return BeautyList(
      children: [
        V2Note(s['inviteHint']),
        const SizedBox(height: 12),
        TextField(
          key: const Key('invite-code'),
          controller: _code,
          autocorrect: false,
          enableSuggestions: false,
          maxLength: 40,
          textCapitalization: TextCapitalization.characters,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(labelText: s['inviteCode'], errorText: error == null ? null : s.error(error)),
        ),
        const SizedBox(height: 8),
        V2Button(key: const Key('invite-send'), label: s['inviteSend'], onPressed: _busy ? null : _submit),
      ],
    );
  }
}
