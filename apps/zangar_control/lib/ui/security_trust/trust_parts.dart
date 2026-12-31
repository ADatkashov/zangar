import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../disputes/models.dart';
import '../paged_view.dart';
import '../strings.dart' show formatWhen;
import 'trust_strings.dart';

/// Operators an incident may be assigned to, as far as this operator is allowed to see them.
typedef Assignees = Future<Map<String, String>> Function();

(String, String) trustForbidden(TrustStrings s) => (s['forbiddenTitle'], s['forbiddenBody']);

String trustWhen(TrustStrings s, DateTime t) => formatWhen(s.lang, t.toLocal());

ZStatusKind severityKind(String code) => switch (code) {
  'HIGH' || 'P0' => ZStatusKind.danger,
  'MEDIUM' || 'P1' => ZStatusKind.pending,
  'LOW' || 'P2' => ZStatusKind.confirmed,
  _ => ZStatusKind.neutral,
};

ZStatusKind statusKind(String code) => switch (code) {
  'OPEN' => ZStatusKind.pending,
  'TRIAGED' || 'CONTAINED' || 'MANUAL_REVIEW' || 'MONITOR_ONLY' || 'ENFORCE' => ZStatusKind.confirmed,
  'RESOLVED' || 'SUCCESS' => ZStatusKind.success,
  'CONFIRMED' || 'DENIED' => ZStatusKind.danger,
  _ => ZStatusKind.neutral,
};

class TrustBadges extends StatelessWidget {
  const TrustBadges(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.xs, children: children);
}

ZStatusBadge severityBadge(TrustStrings s, String code) => ZStatusBadge(kind: severityKind(code), label: s[code]);

ZStatusBadge statusBadge(TrustStrings s, String code) => ZStatusBadge(kind: statusKind(code), label: s[code]);

/// A muted «label: value» line; long ids wrap instead of being clipped.
class TrustLine extends StatelessWidget {
  const TrustLine(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme.bodySmall;
    return Padding(
      padding: const EdgeInsets.only(top: ZSpace.xs),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '$label: ', style: t?.copyWith(color: ZangarColors.of(context).muted)),
            TextSpan(text: value, style: t),
          ],
        ),
      ),
    );
  }
}

/// Loads one value with skeleton, error/forbidden + Retry and data states. A new [version] reads again.
class TrustLoader<T> extends StatefulWidget {
  const TrustLoader({super.key, required this.load, required this.builder, this.version = 0});
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, VoidCallback reload) builder;
  final int version;

  @override
  State<TrustLoader<T>> createState() => _TrustLoaderState<T>();
}

class _TrustLoaderState<T> extends State<TrustLoader<T>> {
  T? _data;
  Object? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(TrustLoader<T> old) {
    super.didUpdateWidget(old);
    if (old.version != widget.version) _load();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() {
      _data = null;
      _error = null;
    });
    try {
      final data = await widget.load();
      if (!mounted || generation != _generation) return;
      setState(() => _data = data);
    } on Object catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    if (error != null) return LoadFailure(error: error, onRetry: _load, forbidden: trustForbidden(TrustStrings.of(context)));
    final data = _data;
    if (data != null) return widget.builder(context, data, _load);
    return ListView(
      key: const Key('trust-loading'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        for (var i = 0; i < 4; i++) const Padding(padding: EdgeInsets.only(bottom: ZSpace.sm), child: ZSkeleton(height: 56)),
      ],
    );
  }
}

/// A detail page inside the shell: back arrow, title and a centred column.
class TrustPageScaffold extends StatelessWidget {
  const TrustPageScaffold({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.sm, ZSpace.xs, ZSpace.md, 0),
            child: Row(
              children: [
                IconButton(
                  key: const Key('trust-back'),
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
              ],
            ),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 820), child: child),
            ),
          ),
        ],
      ),
    ),
  );
}

String trustFailure(TrustStrings s, Object error) {
  if (error is! ControlApiException) return s['failed'];
  final key = 'e.${error.status == 403 ? 'forbidden' : error.code}';
  final text = s[key] == key ? s['failed'] : s[key];
  final id = error.correlationId;
  return id == null || id.isEmpty ? text : '$text ($id)';
}

/// Runs a confirmed change and reports the outcome. True when the screen must read the record again: after success and
/// after a 409, which means the shown copy is stale.
Future<bool> runTrustChange(BuildContext context, Future<void> Function() change) async {
  final s = TrustStrings.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  void say(String text) => messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
  try {
    await change();
    say(s['saved']);
    return true;
  } on Object catch (e) {
    final conflict = e is ControlApiException && e.status == 409;
    say(conflict && e.code == 'version_conflict' ? s['conflict'] : trustFailure(s, e));
    return conflict;
  }
}
