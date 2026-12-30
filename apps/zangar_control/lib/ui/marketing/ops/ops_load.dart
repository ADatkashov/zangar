import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../disputes/models.dart' show ControlApiException;
import '../../localization/loc.dart';
import '../../wired/failure.dart';

/// Operator text of a failed marketing call: the server's problem code when it is a known one, «offline» when the
/// request never got an answer.
String opsFailure(Loc l, Object error) {
  if (error is! ControlApiException) return l['mo.offline'];
  final key = 'mo.err.${error.code}';
  final text = l[key];
  if (text == key) return failureText(l, error);
  final cid = error.correlationId;
  return cid == null || cid.isEmpty ? text : '$text ($cid)';
}

/// Runs a write and reports the outcome in a snack bar. False when it failed.
Future<bool> runOps(BuildContext context, Future<void> Function() action) async {
  final l = Loc.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    await action();
    messenger?.showSnackBar(SnackBar(content: Text(l['mo.done'])));
    return true;
  } catch (e) {
    messenger?.showSnackBar(SnackBar(content: Text(opsFailure(l, e))));
    return false;
  }
}

/// Loading, error, offline and no-permission states around one server read. Stale data stays visible with a notice
/// when a refresh fails, except after 401/403.
class OpsLoad<T> extends StatefulWidget {
  const OpsLoad({super.key, required this.prefix, required this.load, required this.builder, this.compact = false});
  final String prefix;
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, VoidCallback reload) builder;

  /// A small inline block (not a scrolling page): smaller loading and error states.
  final bool compact;

  @override
  State<OpsLoad<T>> createState() => _OpsLoadState<T>();
}

class _OpsLoadState<T> extends State<OpsLoad<T>> {
  T? _data;
  Object? _error;
  bool _loading = true;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.load();
      if (!mounted || generation != _generation) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        if (e is ControlApiException && (e.status == 401 || e.forbidden)) _data = null;
        _error = e;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final p = widget.prefix;
    final data = _data;
    final error = _error;
    if (data != null) {
      final body = widget.builder(context, data, _load);
      if (error == null) return body;
      final stale = Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.xs),
        child: Text('${l['mo.stale']} ${opsFailure(l, error)}', key: Key('$p-stale'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
      );
      return Column(
        mainAxisSize: widget.compact ? MainAxisSize.min : MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [stale, if (widget.compact) body else Expanded(child: body)],
      );
    }
    if (_loading) {
      const skeleton = Padding(padding: EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0), child: ZSkeleton(height: 56));
      return widget.compact ? skeleton : ListView(children: const [skeleton, skeleton, skeleton]);
    }
    if (error is ControlApiException && error.forbidden) {
      if (widget.compact) return Padding(padding: const EdgeInsets.symmetric(horizontal: ZSpace.md), child: Text(l['we.forbidden'], key: Key('$p-forbidden')));
      return ZEmptyState(key: Key('$p-forbidden'), title: l['we.forbidden']);
    }
    final offline = error is! ControlApiException;
    if (widget.compact) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
        child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: ZSpace.xs, children: [
          Text(opsFailure(l, error!), key: Key('$p-error')),
          TextButton(style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 48))), onPressed: _load, child: Text(l['retry'])),
        ]),
      );
    }
    return ZErrorState(
      key: Key(offline ? '$p-offline' : '$p-error'),
      title: offline ? l['mo.offlineTitle'] : l['mcLoadFailed'],
      message: opsFailure(l, error!),
      retryLabel: l['retry'],
      onRetry: _load,
    );
  }
}
