import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Tells the [SeenProbe]s below whether their page is on screen, and when something scrolled.
class SeenScope extends StatefulWidget {
  const SeenScope({super.key, required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  State<SeenScope> createState() => _SeenScopeState();
}

class _SeenScopeState extends State<SeenScope> {
  final _scrolled = ValueNotifier<int>(0);

  @override
  void dispose() {
    _scrolled.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollNotification>(
        onNotification: (_) {
          _scrolled.value++;
          return false;
        },
        child: _Seen(active: widget.active, scrolled: _scrolled, child: widget.child),
      );
}

class _Seen extends InheritedWidget {
  const _Seen({required this.active, required this.scrolled, required super.child});
  final bool active;
  final ValueListenable<int> scrolled;

  @override
  bool updateShouldNotify(_Seen old) => active != old.active;
}

/// Calls [onSeen] once, when at least half of [child] is really visible. Without a [SeenScope] above it does nothing.
class SeenProbe extends StatefulWidget {
  const SeenProbe({super.key, required this.onSeen, required this.child});
  final VoidCallback onSeen;
  final Widget child;

  @override
  State<SeenProbe> createState() => _SeenProbeState();
}

class _SeenProbeState extends State<SeenProbe> {
  ValueListenable<int>? _scrolled;
  bool _active = false;
  bool _current = true;
  bool _done = false;
  bool _queued = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = context.dependOnInheritedWidgetOfExactType<_Seen>();
    _active = scope?.active ?? false;
    _current = ModalRoute.of(context)?.isCurrent ?? true;
    if (_scrolled != scope?.scrolled) {
      _scrolled?.removeListener(_queue);
      _scrolled = scope?.scrolled?..addListener(_queue);
    }
    _queue();
  }

  @override
  void dispose() {
    _scrolled?.removeListener(_queue);
    super.dispose();
  }

  /// Looks after the next frame, when the layout is settled.
  void _queue() {
    if (_done || _queued || !_active || !_current) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      if (!mounted || _done || !_active || !_current || !_visible()) return;
      _done = true;
      widget.onSeen();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  bool _visible() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
    RenderBox? viewport;
    for (var p = box.parent; p != null; p = p.parent) {
      if (p is RenderViewportBase && p.axis == Axis.vertical) viewport = p;
    }
    if (viewport == null) return false;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final seen = rect.intersect(viewport.localToGlobal(Offset.zero) & viewport.size);
    return seen.width > 0 && seen.height > 0 && seen.width * seen.height >= rect.width * rect.height / 2;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
