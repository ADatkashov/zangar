import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'paged_view.dart' show LoadFailure;
import 'phone_queue.dart';
import 'review_v31_parts.dart';
import 'strings.dart';

/// The frame of one moderation queue: spinner, failure with retry, honest empty state, the «more may exist» note and
/// the choice between the three-column workspace and the narrow list.
class ModerationQueueBody extends StatelessWidget {
  const ModerationQueueBody({
    super.key,
    required this.loaded,
    required this.error,
    required this.empty,
    required this.onReload,
    required this.wide,
    required this.rows,
    this.capped,
  });
  final bool loaded;
  final bool empty;
  final Object? error;

  /// Most records one request returns, when the queue reached it.
  final int? capped;
  final Future<void> Function() onReload;
  final WidgetBuilder wide;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    if (!loaded) {
      return error == null
          ? const Center(child: CircularProgressIndicator())
          : LoadFailure(key: const Key('mod-failed'), error: error!, onRetry: onReload);
    }
    if (empty) {
      return ZStateView(key: const Key('mod-empty'), icon: Icons.visibility_outlined, title: s['modEmpty'], message: s['modEmptyBody']);
    }
    final note = capped == null
        ? null
        : Padding(
            key: const Key('mod-capped'),
            padding: const EdgeInsets.fromLTRB(ZSpace.lg, ZSpace.xs, ZSpace.lg, 0),
            child: Text(
              s['modCapped'].replaceFirst('{n}', '$capped'),
              style: ZV31Text.caption.copyWith(color: v31Of(context).inkMuted),
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?note,
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => v31Wide(context, box)
                ? wide(context)
                : RefreshIndicator(
                    onRefresh: onReload,
                    // Phone rows are flat and run edge to edge (Figma 127:252000).
                    child: phoneQueue(context)
                        ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: rows)
                        : ListView(
                            padding: const EdgeInsets.all(ZSpace.md),
                            children: [V31Pane(padding: EdgeInsets.zero, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows))],
                          ),
                  ),
          ),
        ),
      ],
    );
  }
}
