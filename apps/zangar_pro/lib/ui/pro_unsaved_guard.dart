import 'package:material_ui/material_ui.dart';

import 'strings.dart';

/// Central back-navigation guard for forms. While [isDirty] is true, the system back button/gesture and
/// the app-bar arrow ask before leaving; a clean form pops normally (keeps the predictive back animation).
/// A programmatic `Navigator.pop(result)` after a successful submit is never blocked.
class ProUnsavedGuard extends StatelessWidget {
  const ProUnsavedGuard({super.key, required this.isDirty, required this.child, this.listenable, this.onDiscard});
  final bool Function() isDirty;
  final Widget child;

  /// Runs when the person confirms leaving, before the page pops.
  final VoidCallback? onDiscard;

  /// Rebuilds the guard when typed text changes (merge the form's controllers).
  final Listenable? listenable;

  @override
  Widget build(BuildContext context) {
    Widget guard(BuildContext context) => PopScope<Object?>(
      canPop: !isDirty(),
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await confirmDiscard(context);
        if (leave && context.mounted) {
          onDiscard?.call();
          Navigator.of(context).pop();
        }
      },
      child: child,
    );
    final l = listenable;
    return l == null ? guard(context) : ListenableBuilder(listenable: l, builder: (c, _) => guard(c));
  }
}

/// «Выйти без сохранения?» dialog: true when the person chooses to leave.
Future<bool> confirmDiscard(BuildContext context) async {
  final s = Strings.of(context);
  final leave = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      key: const Key('discard-dialog'),
      title: Text(s['discardTitle']),
      content: Text(s['discardBody']),
      actions: [
        TextButton(key: const Key('discard-stay'), onPressed: () => Navigator.of(c).pop(false), child: Text(s['discardStay'])),
        TextButton(key: const Key('discard-leave'), onPressed: () => Navigator.of(c).pop(true), child: Text(s['discardLeave'])),
      ],
    ),
  );
  return leave ?? false;
}
