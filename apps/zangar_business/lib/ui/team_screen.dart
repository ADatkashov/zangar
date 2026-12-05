import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'strings.dart';

/// The company's specialists as the server knows them (read-only: Control creates and links specialists).
class TeamScreen extends StatefulWidget {
  const TeamScreen({super.key, required this.api, required this.onSignOut});
  final OrdersApi api;
  final VoidCallback onSignOut;

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> {
  List<Specialist>? _list;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final l = await widget.api.specialists();
      if (!mounted) return;
      setState(() => _list = l);
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s['team']), actions: [
        IconButton(key: const Key('refresh-team'), tooltip: s['refresh'], onPressed: _load, icon: const Icon(Icons.refresh)),
        IconButton(key: const Key('sign-out'), tooltip: s['signOut'], onPressed: widget.onSignOut, icon: const Icon(Icons.logout)),
      ]),
      body: _body(s),
    );
  }

  Widget _body(Strings s) {
    if (_failed && _list == null) {
      return ZErrorState(key: const Key('team-error'), title: s['loadFailedTitle'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load);
    }
    final l = _list;
    if (l == null) return const Center(child: CircularProgressIndicator());
    if (l.isEmpty) return ZEmptyState(key: const Key('team-empty'), title: s['teamEmptyTitle'], message: s['teamEmptyBody'], actionLabel: s['refresh'], onAction: _load);
    return ListView.separated(
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: l.length,
      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.sm),
      itemBuilder: (_, i) => ZCard(
        key: Key('specialist-${l[i].id}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l[i].name, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: ZSpace.sm),
          ZStatusBadge(kind: l[i].linked ? ZStatusKind.success : ZStatusKind.neutral, label: l[i].linked ? s['linked'] : s['notLinked']),
        ]),
      ),
    );
  }
}
