import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'app_lock.dart';
import 'gate.dart';
import 'strings.dart';

/// Call after sign-in. Proposes the lock when the device has a fingerprint or face and the account has not declined it.
/// Completes when the screen is closed (at once when nothing is shown), so another offer can follow it.
Future<void> maybeOfferAppLock(AppLock? lock, GlobalKey<NavigatorState> navigator) async {
  if (lock == null) return;
  try {
    await lock.whenUnlocked();
    if (!await lock.shouldOffer()) return;
    final nav = navigator.currentState;
    if (nav == null) return;
    await nav.push(MaterialPageRoute<void>(fullscreenDialog: true, settings: const RouteSettings(name: 'app-lock-offer'), builder: (_) => AppLockOfferScreen(lock: lock)));
  } on Object {
    // An offer is optional.
  }
}

class AppLockOfferScreen extends StatefulWidget {
  const AppLockOfferScreen({super.key, required this.lock});
  final AppLock lock;

  @override
  State<AppLockOfferScreen> createState() => _AppLockOfferScreenState();
}

class _AppLockOfferScreenState extends State<AppLockOfferScreen> {
  late final StreamSubscription<void> _signedOut;
  LockProblem? _problem;
  bool _working = false;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _signedOut = widget.lock.signedOut.listen((_) => _close());
  }

  @override
  void dispose() {
    unawaited(_signedOut.cancel());
    super.dispose();
  }

  void _close() {
    if (_closed || !mounted) return;
    _closed = true;
    final route = ModalRoute.of(context);
    if (route != null && route.isActive) Navigator.of(context).removeRoute(route);
  }

  Future<void> _enable() async {
    setState(() => _working = true);
    final problem = await widget.lock.enable(appLockPrompt(context, 'reasonEnable'));
    if (!mounted) return;
    setState(() {
      _working = false;
      _problem = problem;
    });
    if (problem == null) _close();
  }

  Future<void> _skip() async {
    await widget.lock.decline();
    _close();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final z = ZangarColors.of(context);
    String text(String key) => appLockText(context, key);
    return PopScope(
      // Back means "not now", like the button.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && !_closed) unawaited(widget.lock.decline());
      },
      child: AppLockPage(
        key: const Key('app-lock-offer'),
        icon: Icons.fingerprint,
        title: text('offerTitle'),
        body: text('offerBody'),
        message: _problem == null ? null : appLockProblemText(context, _problem!),
        actions: [
          Text(text('offerLater'), textAlign: TextAlign.center, style: theme.textTheme.bodySmall?.copyWith(color: z.muted)),
          const SizedBox(height: ZSpace.sm),
          FilledButton(
            key: const Key('app-lock-offer-enable'),
            onPressed: _working ? null : _enable,
            child: _working ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5)) : Text(text('enable')),
          ),
          TextButton(key: const Key('app-lock-offer-skip'), onPressed: _working ? null : _skip, child: Text(text('skip'))),
        ],
      ),
    );
  }
}
