import 'package:material_ui/material_ui.dart';

import 'strings.dart';

/// Warns before a form screen is left with unsaved input (system Back, gesture or in-app back).
///
/// While [dirty] is true the route cannot pop silently: Back asks "Discard changes?" first. When nothing was entered
/// (or the form was already sent) Back and the iOS swipe-back behave normally. Programmatic `Navigator.pop` after a
/// successful save is never blocked.
class UnsavedChangesGuard extends StatelessWidget {
  const UnsavedChangesGuard({super.key, required this.listenable, required this.dirty, required this.child});

  /// Rebuilds the guard whenever the form input changes (text controllers, selections).
  final Listenable listenable;
  final bool Function() dirty;
  final Widget child;

  static Future<bool> confirmDiscard(BuildContext context) async {
    final s = Strings.of(context);
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('unsaved-dialog'),
        title: Text(s['unsavedTitle']),
        content: Text(s['unsavedBody']),
        actions: [
          TextButton(key: const Key('unsaved-stay'), onPressed: () => Navigator.of(ctx).pop(false), child: Text(s['unsavedStay'])),
          TextButton(key: const Key('unsaved-leave'), onPressed: () => Navigator.of(ctx).pop(true), child: Text(s['unsavedLeave'])),
        ],
      ),
    );
    return leave ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) => PopScope(
        canPop: !dirty(),
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          final nav = Navigator.of(context);
          if (await confirmDiscard(context)) nav.pop();
        },
        child: child,
      ),
    );
  }
}
