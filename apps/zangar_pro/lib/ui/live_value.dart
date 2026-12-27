import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

/// Keeps a pushed detail screen current: it opened with [initial] and re-reads with [load] when [topics] change.
/// A null or failed read keeps what is shown. The built screen keeps its own state (scroll, typed text).
class LiveValue<T extends Object> extends StatefulWidget {
  const LiveValue({
    super.key,
    required this.initial,
    required this.topics,
    required this.load,
    required this.builder,
    this.bookingId,
  });

  final T initial;
  final Set<String> topics;
  final Future<T?> Function() load;
  final Widget Function(BuildContext context, T value) builder;
  final String? bookingId;

  @override
  State<LiveValue<T>> createState() => _LiveValueState<T>();
}

class _LiveValueState<T extends Object> extends State<LiveValue<T>> {
  late T _value = widget.initial;

  Future<void> _refresh() async {
    final fresh = await widget.load();
    if (mounted && fresh != null) setState(() => _value = fresh);
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: widget.topics,
    bookingId: widget.bookingId,
    onRefresh: _refresh,
    child: widget.builder(context, _value),
  );
}
