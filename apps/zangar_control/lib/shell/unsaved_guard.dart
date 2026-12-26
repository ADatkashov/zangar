import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:material_ui/material_ui.dart';

import '../ui/strings.dart';

/// Protects an editor screen from losing unsaved input on system/gesture Back and in-app back (`maybePop`).
///
/// Dirty detection needs no per-form code: the values of every text field and switch/checkbox in the subtree are
/// snapshotted when the user first touches the screen and compared on Back. A programmatic `Navigator.pop(result)`
/// after a successful save is never intercepted. Snapshots live in memory only and are never logged.
class UnsavedChangesGuard extends StatefulWidget {
  const UnsavedChangesGuard({
    super.key,
    required this.child,
    this.isDirty,
    this.discardResult = false,
  });
  final Widget child;

  /// Overrides the automatic detection (for editors that keep their state outside text fields and switches).
  final bool Function()? isDirty;

  /// Value the route completes with when the operator confirms discarding: `false` for form pages (`bool?` = saved),
  /// `null` for dialogs returning an object (Back/barrier then behaves like Cancel).
  final Object? discardResult;

  @override
  State<UnsavedChangesGuard> createState() => _UnsavedChangesGuardState();
}

class _UnsavedChangesGuardState extends State<UnsavedChangesGuard> {
  String? _baseline;
  bool _touched = false;

  /// iOS only: a route with `canPop: false` loses the swipe-back gesture, so a clean form must allow the pop.
  bool _swipeable = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_touched) _baseline = formSnapshot(context);
    });
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      WidgetsBinding.instance.addPostFrameCallback(_watchDirty);
    }
  }

  /// Re-evaluated after every drawn frame: any input change draws one. Does not schedule frames itself.
  void _watchDirty(Duration _) {
    if (!mounted) return;
    // Before the first touch only focused typing counts: late-loaded data must not block the gesture.
    final clean = widget.isDirty == null && !_touched && !_typing
        ? true
        : !_dirty;
    if (clean != _swipeable) setState(() => _swipeable = clean);
    WidgetsBinding.instance.addPostFrameCallback(_watchDirty);
  }

  bool get _typing =>
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<EditableText>() !=
      null;

  void _touch() {
    if (_touched) return;
    _touched = true;
    // Data may have loaded after the first frame: re-baseline on the first touch, unless a text field already has focus
    // (autofocus) and the operator may have typed before touching anything.
    if (!_typing || _baseline == null) _baseline = formSnapshot(context);
  }

  bool get _dirty =>
      widget.isDirty?.call() ??
      (_baseline != null && _baseline != formSnapshot(context));

  Future<void> _onPop(bool didPop, Object? result) async {
    if (didPop) return;
    final nav = Navigator.of(context);
    if (!_dirty || await confirmDiscard(context) == true) {
      nav.pop(result ?? widget.discardResult);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: _swipeable,
    onPopInvokedWithResult: _onPop,
    child: Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _touch(),
      child: widget.child,
    ),
  );
}

/// Unsaved input of an editor that lives inside a shell section (not on its own route): the shell asks before it
/// leaves that section, and [discard] throws the draft away when the operator confirms.
class SectionDraftGuard {
  bool Function()? isDirty;
  VoidCallback? discard;

  bool get dirty => isDirty?.call() ?? false;
}

/// Asks whether to discard unsaved input. Returns true to discard, false/null to stay.
Future<bool?> confirmDiscard(BuildContext context) {
  final s = Strings.of(context);
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const Key('unsaved-dialog'),
      title: Text(s['unsavedTitle']),
      content: Text(s['unsavedBody']),
      actions: [
        TextButton(
          key: const Key('unsaved-stay'),
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(s['unsavedStay']),
        ),
        TextButton(
          key: const Key('unsaved-discard'),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(s['unsavedDiscard']),
        ),
      ],
    ),
  );
}

/// Stable string of the editable values under [context] (text fields, switches, checkboxes).
String formSnapshot(BuildContext context) {
  final out = StringBuffer();
  void visit(Element e) {
    final w = e.widget;
    if (w is EditableText) {
      out.write('t${w.controller.text.length}:${w.controller.text}|');
    } else if (w is Switch) {
      out.write('s${w.value}|');
    } else if (w is Checkbox) {
      out.write('c${w.value}|');
    }
    e.visitChildren(visit);
  }

  (context as Element).visitChildren(visit);
  return out.toString();
}
