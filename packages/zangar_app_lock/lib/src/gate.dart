import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'app_lock.dart';
import 'strings.dart';

/// Makes the app's [AppLock] reachable by the settings screens.
class AppLockScope extends InheritedNotifier<AppLock> {
  const AppLockScope({super.key, required AppLock lock, required super.child}) : super(notifier: lock);

  static AppLock? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppLockScope>()?.notifier;
}

/// Covers the whole app while it is locked; install it in `MaterialApp.builder`. The app underneath keeps its state but is
/// neither drawn, focusable nor announced. Without a [lock] (web, tests) it is the child alone.
class AppLockGate extends StatelessWidget {
  const AppLockGate({super.key, required this.lock, required this.signOut, required this.navigator, required this.child});
  final AppLock? lock;

  /// The app's full sign-out.
  final Future<void> Function() signOut;
  final GlobalKey<NavigatorState> navigator;
  final Widget child;

  Future<void> _signOutInstead(AppLock lock) => lock.signOutInstead(() async {
        await signOut();
        // Screens of the account that just signed out must not stay above the signed-out app.
        navigator.currentState?.popUntil((r) => r.isFirst);
      });

  @override
  Widget build(BuildContext context) {
    final lock = this.lock;
    if (lock == null) return child;
    return AppLockScope(
      lock: lock,
      child: ListenableBuilder(
        listenable: lock,
        child: child,
        builder: (context, child) => Stack(
          fit: StackFit.expand,
          children: [
            Offstage(offstage: lock.locked, child: TickerMode(enabled: !lock.locked, child: ExcludeFocus(excluding: lock.locked, child: child!))),
            if (lock.locked) AppLockScreen(lock: lock, onSignInAgain: () => _signOutInstead(lock)),
          ],
        ),
      ),
    );
  }
}

/// The lock itself: asks for the fingerprint or face once on arrival, then on the button.
class AppLockScreen extends StatefulWidget {
  const AppLockScreen({super.key, required this.lock, required this.onSignInAgain});
  final AppLock lock;
  final Future<void> Function() onSignInAgain;

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  void _unlock() {
    if (mounted && widget.lock.problem != LockProblem.changed) unawaited(widget.lock.unlock(appLockPrompt(context, 'reasonUnlock')));
  }

  @override
  Widget build(BuildContext context) {
    final lock = widget.lock;
    final theme = Theme.of(context);
    final z = ZangarColors.of(context);
    final problem = lock.problem;
    final changed = problem == LockProblem.changed;
    String text(String key) => appLockText(context, key);
    return AppLockPage(
      key: const Key('app-lock'),
      icon: changed ? Icons.gpp_maybe_outlined : Icons.fingerprint,
      title: text('lockedTitle'),
      body: changed ? null : text('lockedBody'),
      message: problem == null ? null : appLockProblemText(context, problem),
      actions: [
        if (changed)
          FilledButton(key: const Key('app-lock-sign-in-again'), onPressed: lock.busy ? null : widget.onSignInAgain, child: Text(text('signInAgain')))
        else ...[
          FilledButton(
            key: const Key('app-lock-unlock'),
            onPressed: lock.busy ? null : _unlock,
            child: lock.busy ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5)) : Text(text('unlock')),
          ),
          TextButton(key: const Key('app-lock-other-way'), onPressed: lock.busy ? null : widget.onSignInAgain, child: Text(text('otherWay'))),
          Text(text('otherWayNote'), textAlign: TextAlign.center, style: theme.textTheme.bodySmall?.copyWith(color: z.muted)),
        ],
      ],
    );
  }
}

/// Full-screen layout shared by the lock and the offer: medallion, title, text, message, buttons. Scrolls on small screens
/// and with large text.
class AppLockPage extends StatelessWidget {
  const AppLockPage({super.key, required this.icon, required this.title, this.body, this.message, required this.actions});
  final IconData icon;
  final String title;
  final String? body;
  final String? message;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final z = ZangarColors.of(context);
    return Scaffold(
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
                        child: Icon(icon, size: 64, color: z.primary),
                      ),
                    ),
                    const SizedBox(height: ZSpace.lg),
                    Semantics(header: true, child: Text(title, textAlign: TextAlign.center, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: z.ink))),
                    if (body != null) ...[
                      const SizedBox(height: ZSpace.sm),
                      Text(body!, textAlign: TextAlign.center, style: theme.textTheme.bodyLarge?.copyWith(color: z.muted)),
                    ],
                    if (message != null) ...[
                      const SizedBox(height: ZSpace.md),
                      Semantics(liveRegion: true, child: Text(message!, key: const Key('app-lock-message'), textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: z.danger))),
                    ],
                    const Spacer(),
                    const SizedBox(height: ZSpace.lg),
                    ...actions,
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
