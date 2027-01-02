import 'package:material_ui/material_ui.dart';

import 'nested_body.dart';

/// Keeps visited sections alive so switching sections does not lose the filters, search text and scroll position the
/// operator set up. A section left for longer than [maxAge] is rebuilt on return, so its data is never badly stale.
/// Only the current section is painted, hit-tested and ticking.
class SectionStack extends StatefulWidget {
  const SectionStack({
    super.key,
    required this.current,
    required this.count,
    required this.build,
    this.navigatorKey,
    this.detail,
    this.onExpired,
    this.maxAge = const Duration(minutes: 2),
    this.now = DateTime.now,
  });

  final int current;
  final int count;
  final Widget Function(int index) build;

  /// Each section lives in its own Navigator so pushed details keep the shell chrome.
  final GlobalKey<NavigatorState> Function(int index)? navigatorKey;
  final ValueNotifier<NestedPage> Function(int index)? detail;

  /// A section about to be rebuilt: its owner must hand out a new [navigatorKey], or the old navigator moves into the
  /// rebuilt section with its stale pages and stops reporting them.
  final ValueChanged<int>? onExpired;
  final Duration maxAge;
  final DateTime Function() now;

  @override
  State<SectionStack> createState() => _SectionStackState();
}

class _SectionStackState extends State<SectionStack> {
  final Map<int, DateTime> _leftAt = {};
  final Map<int, int> _generation = {};
  final Set<int> _built = {};
  int? _shown;

  @override
  void didUpdateWidget(SectionStack old) {
    super.didUpdateWidget(old);
    _enter(widget.current);
  }

  void _enter(int index) {
    if (_shown == index) return;
    final previous = _shown;
    if (previous != null) _leftAt[previous] = widget.now();
    final left = _leftAt[index];
    if (left != null && widget.now().difference(left) > widget.maxAge) {
      _built.remove(index);
      _generation[index] = (_generation[index] ?? 0) + 1;
      widget.onExpired?.call(index);
    }
    _shown = index;
  }

  @override
  Widget build(BuildContext context) {
    _enter(widget.current);
    _built.add(widget.current);
    return IndexedStack(
      index: widget.current,
      children: [
        for (var i = 0; i < widget.count; i++)
          if (_built.contains(i))
            TickerMode(
              enabled: i == widget.current,
              child: ExcludeFocus(
                excluding: i != widget.current,
                child: widget.navigatorKey == null
                    ? KeyedSubtree(
                        key: ValueKey('${i}_${_generation[i] ?? 0}'),
                        child: widget.build(i),
                      )
                    : NestedBody(
                        key: ValueKey('${i}_${_generation[i] ?? 0}'),
                        navigatorKey: widget.navigatorKey!(i),
                        detail: widget.detail?.call(i),
                        child: widget.build(i),
                      ),
              ),
            )
          else
            const SizedBox.shrink(),
      ],
    );
  }
}
