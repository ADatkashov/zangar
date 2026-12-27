import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'passkeys.dart';
import 'strings.dart';

/// Call after sign-in. Shows the setup offer once per account and device, only when this device can hold a passkey and the
/// account has none yet; skipping counts as asked. Never blocks or fails the sign-in itself.
Future<void> maybeOfferPasskey(Passkeys passkeys, GlobalKey<NavigatorState> navigator) async {
  try {
    if (!await passkeys.supported() || !await passkeys.shouldOffer()) return;
    final nav = navigator.currentState;
    if (nav == null) return;
    await passkeys.markOffered();
    unawaited(nav.push(MaterialPageRoute<void>(fullscreenDialog: true, settings: const RouteSettings(name: 'passkey-offer'), builder: (_) => PasskeyOfferScreen(passkeys: passkeys))));
  } on Object {
    // An offer is optional.
  }
}

class PasskeyOfferScreen extends StatefulWidget {
  const PasskeyOfferScreen({super.key, required this.passkeys});
  final Passkeys passkeys;

  @override
  State<PasskeyOfferScreen> createState() => _PasskeyOfferScreenState();
}

class _PasskeyOfferScreenState extends State<PasskeyOfferScreen> {
  late final PasskeysController _controller = PasskeysController(widget.passkeys);
  late final StreamSubscription<void> _signedOut;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
    _signedOut = widget.passkeys.signedOut.listen((_) => _close());
  }

  @override
  void dispose() {
    unawaited(_signedOut.cancel());
    _controller.dispose();
    super.dispose();
  }

  void _close() {
    final route = ModalRoute.of(context);
    if (mounted && route != null && route.isActive) Navigator.of(context).removeRoute(route);
  }

  Future<void> _setUp() async {
    final result = await _controller.add();
    if (mounted && result == PasskeyRegistration.registered) setState(() => _done = true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final z = ZangarColors.of(context);
    final notice = _controller.notice;
    String text(String key) => passkeyText(context, key);
    return Scaffold(
      key: const Key('passkey-offer'),
      backgroundColor: z.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.all(ZSpace.lg),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - ZSpace.lg * 2),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Spacer(),
                    Center(
                      child: Container(
                        width: 112,
                        height: 112,
                        decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(32)),
                        child: Icon(_done ? Icons.verified_user_outlined : Icons.fingerprint, size: 64, color: z.primary),
                      ),
                    ),
                    const SizedBox(height: ZSpace.lg),
                    Semantics(header: true, child: Text(text(_done ? 'ready' : 'offerTitle'), textAlign: TextAlign.center, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: z.ink))),
                    const SizedBox(height: ZSpace.sm),
                    Text(text(_done ? 'readyBody' : 'offerBody'), textAlign: TextAlign.center, style: theme.textTheme.bodyLarge?.copyWith(color: z.muted)),
                    if (!_done && notice != null && notice != PasskeyNotice.added) ...[
                      const SizedBox(height: ZSpace.md),
                      Text(text(notice.name), key: const Key('passkey-offer-message'), textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: z.danger)),
                    ],
                    const Spacer(),
                    const SizedBox(height: ZSpace.lg),
                    if (_done)
                      FilledButton(key: const Key('passkey-offer-done'), onPressed: _close, child: Text(text('done')))
                    else ...[
                      Text(text('offerLater'), textAlign: TextAlign.center, style: theme.textTheme.bodySmall?.copyWith(color: z.muted)),
                      const SizedBox(height: ZSpace.sm),
                      FilledButton(
                        key: const Key('passkey-offer-setup'),
                        onPressed: _controller.acting ? null : _setUp,
                        child: _controller.acting ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5)) : Text(text('setup')),
                      ),
                      TextButton(key: const Key('passkey-offer-skip'), onPressed: _controller.acting ? null : _close, child: Text(text('skip'))),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
