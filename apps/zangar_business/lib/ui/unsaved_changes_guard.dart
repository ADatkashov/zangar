import 'package:material_ui/material_ui.dart';

import 'strings.dart';

/// Central «leave without saving?» guard for edit forms. System Back, the iOS swipe and the in-app arrow
/// (`Navigator.maybePop`) ask for confirmation once any watched field differs from its value at first build;
/// a programmatic `Navigator.pop` after a successful save is not affected. Clean forms leave immediately.
class UnsavedChangesGuard extends StatefulWidget {
  const UnsavedChangesGuard({
    super.key,
    required this.controllers,
    required this.child,
    this.extraDirty = false,
  });

  final List<TextEditingController> controllers;

  /// Non-text state (switches, pickers) that also counts as a change.
  final bool extraDirty;
  final Widget child;

  @override
  State<UnsavedChangesGuard> createState() => _UnsavedChangesGuardState();
}

class _UnsavedChangesGuardState extends State<UnsavedChangesGuard> {
  List<String>? _initial;

  @override
  void initState() {
    super.initState();
    // After the first frame: some forms prefill a controller in didChangeDependencies.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() => _initial = [for (final c in widget.controllers) c.text]);
      }
    });
  }

  bool get _dirty {
    final initial = _initial;
    if (initial == null) return widget.extraDirty;
    for (var i = 0; i < widget.controllers.length && i < initial.length; i++) {
      if (widget.controllers[i].text != initial[i]) {
        return true;
      }
    }
    return widget.extraDirty;
  }

  Future<void> _confirmLeave() async {
    final s = Strings.of(context);
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s['discardTitle']),
        content: Text(s['discardBody']),
        actions: [
          TextButton(
            key: const Key('discard-stay'),
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(s['discardStay']),
          ),
          TextButton(
            key: const Key('discard-leave'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(s['discardLeave']),
          ),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge(widget.controllers),
    builder: (context, _) => PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: widget.child,
    ),
  );
}
