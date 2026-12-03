import 'package:material_ui/material_ui.dart';

import '../booking/models.dart';
import 'components.dart';
import 'strings.dart';
import 'theme.dart';

/// Runs [load] and renders loading (skeleton) / not-connected / error / empty / data. Re-runs on [reload].
class AsyncList<T> extends StatefulWidget {
  const AsyncList({
    super.key,
    required this.load,
    required this.builder,
    required this.emptyTitle,
    required this.emptyBody,
    this.skeletonRows = 3,
  });

  final Future<List<T>> Function() load;
  final Widget Function(BuildContext, List<T>) builder;
  final String emptyTitle;
  final String emptyBody;
  final int skeletonRows;

  @override
  State<AsyncList<T>> createState() => _AsyncListState<T>();
}

class _AsyncListState<T> extends State<AsyncList<T>> {
  late Future<List<T>> _f = _start();

  /// The future is created outside `build`, so an immediate failure must not be reported as "unhandled" before
  /// the FutureBuilder subscribes; the error itself still reaches the builder.
  Future<List<T>> _start() {
    final f = widget.load();
    f.then<void>((_) {}, onError: (Object _) {});
    return f;
  }

  void _reload() {
    final next = _start();
    setState(() {
      _f = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<List<T>>(
      future: _f,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Column(
            key: const Key('loading'),
            children: [for (var i = 0; i < widget.skeletonRows; i++) const Padding(padding: EdgeInsets.only(bottom: 10), child: _SkeletonRow())],
          );
        }
        final err = snap.error;
        if (err is ContractUnavailable) {
          return StateMessage(
            key: const Key('not-connected'),
            icon: Icons.link_off,
            title: s['notConnectedTitle'],
            body: s['notConnectedBody'],
            actionLabel: s['retryLoad'],
            onAction: _reload,
          );
        }
        if (err != null) {
          return StateMessage(
            key: const Key('load-error'),
            icon: Icons.wifi_off,
            title: s['loadFailedTitle'],
            body: s['loadFailedBody'],
            actionLabel: s['retryLoad'],
            onAction: _reload,
          );
        }
        final data = snap.data!;
        if (data.isEmpty) {
          return StateMessage(
            key: const Key('empty'),
            title: widget.emptyTitle,
            body: widget.emptyBody,
            actionLabel: s['refreshList'],
            onAction: _reload,
          );
        }
        return widget.builder(context, data);
      },
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();
  @override
  Widget build(BuildContext context) => const ZCard(
        child: Row(children: [
          SkeletonBlock(width: 48, height: 48, circle: true),
          SizedBox(width: ZSpace.md),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [SkeletonBlock(width: 140), SizedBox(height: 8), SkeletonBlock(width: 200, height: 12)])),
          SkeletonBlock(width: 56, height: 14),
        ]),
      );
}
