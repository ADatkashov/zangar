import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/disputes_api.dart';
import '../disputes/models.dart';
import '../partners/partners_api.dart';
import 'access_denied_screen.dart';
import 'dispute_screen.dart';
import 'onboarding_screen.dart';
import 'strings.dart';

String reasonLabel(Strings s, String reason) => switch (reason) {
  'price' => s['reasonPrice'],
  'quality' => s['reasonQuality'],
  'no_show' => s['reasonNoShow'],
  'damage' => s['reasonDamage'],
  _ => s['reasonOther'],
};

/// Open customer reports, read from the server. Control sees all tenants; the role and audience are enforced server-side.
class QueueScreen extends StatefulWidget {
  const QueueScreen({
    super.key,
    required this.api,
    this.onSignOut,
    this.partners,
    this.onGoHome,
    this.onGoSettings,
  });
  final DisputesApi api;
  final PartnersApi? partners;

  /// Exits offered by the access-denied state (slot 005); null hides the button.
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  /// Shown as an app-bar action only when set (the shell keeps sign-out in the profile).
  final VoidCallback? onSignOut;

  @override
  State<QueueScreen> createState() => _QueueScreenState();
}

class _QueueScreenState extends State<QueueScreen> {
  List<Dispute>? _items;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.api.open();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _open(Dispute d) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DisputeScreen(dispute: d, api: widget.api),
      ),
    );
    if (mounted) _load(); // the list always reflects the server
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s['queue']),
        actions: [
          if (widget.partners != null)
            IconButton(
              key: const Key('onboarding'),
              tooltip: s['onboarding'],
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => OnboardingScreen(api: widget.partners!),
                ),
              ),
              icon: const Icon(Icons.person_add_alt_1),
            ),
          IconButton(
            key: const Key('refresh'),
            tooltip: s['refresh'],
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
          if (widget.onSignOut != null)
            IconButton(
              key: const Key('sign-out'),
              tooltip: s['signOut'],
              onPressed: widget.onSignOut,
              icon: const Icon(Icons.logout),
            ),
        ],
      ),
      body: _body(s),
    );
  }

  Widget _body(Strings s) {
    if (_loading && _items == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 3; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: ZSpace.md),
              child: ZSkeleton(height: 96),
            ),
        ],
      );
    }
    final e = _error;
    if (e != null) {
      if (e is ControlApiException && e.forbidden) {
        return AccessDeniedScreen(
          key: const Key('forbidden'),
          onHome: widget.onGoHome,
          onSettings: widget.onGoSettings,
        );
      }
      return ZErrorState(
        key: const Key('queue-error'),
        title: s['loadFailedTitle'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    final items = _items!;
    if (items.isEmpty) {
      return ZEmptyState(
        key: const Key('queue-empty'),
        title: s['emptyTitle'],
        message: s['emptyBody'],
        actionLabel: s['refresh'],
        onAction: _load,
      );
    }
    return LayoutBuilder(
      builder: (context, bounds) {
        final wide =
            bounds.maxWidth >= 740 &&
            MediaQuery.textScalerOf(context).scale(16) <= 20;
        return RefreshIndicator(
          onRefresh: _load,
          child: wide ? _table(s, items) : _cards(s, items),
        );
      },
    );
  }

  Widget _cards(Strings s, List<Dispute> items) {
    return ListView.separated(
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
      itemBuilder: (context, i) {
        final d = items[i];
        return ZCard(
          key: Key('dispute-${d.id}'),
          onTap: () => _open(d),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: ZSpace.sm,
                runSpacing: ZSpace.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    reasonLabel(s, d.reason),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  ZStatusBadge(
                    kind: ZStatusKind.pending,
                    label: s['statusOpen'],
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.xs),
              Text(d.description, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: ZSpace.xs),
              Text(
                '${s['opened']}: ${formatWhen(s.lang, d.createdAt)}',
                style: TextStyle(color: ZangarColors.of(context).muted),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _table(Strings s, List<Dispute> items) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final columns = [
      s['order'],
      s['tableReason'],
      s['tableDescription'],
      s['opened'],
      s['tableStatus'],
    ];
    return ListView.separated(
      key: const Key('disputes-table'),
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: items.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.xs),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: ZSpace.md,
              vertical: ZSpace.sm,
            ),
            child: _DisputeColumns(
              cells: [
                for (final column in columns)
                  Text(column, style: theme.textTheme.labelLarge),
              ],
            ),
          );
        }
        final dispute = items[index - 1];
        return ZCard(
          key: Key('dispute-${dispute.id}'),
          onTap: () => _open(dispute),
          child: _DisputeColumns(
            cells: [
              Text(
                dispute.bookingId,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.primary,
                ),
              ),
              Text(reasonLabel(s, dispute.reason)),
              Text(
                dispute.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              Text(formatWhen(s.lang, dispute.createdAt)),
              ZStatusBadge(kind: ZStatusKind.pending, label: s['statusOpen']),
            ],
          ),
        );
      },
    );
  }
}

class _DisputeColumns extends StatelessWidget {
  const _DisputeColumns({required this.cells});
  final List<Widget> cells;

  @override
  Widget build(BuildContext context) {
    const widths = [3, 2, 4, 2, 2];
    return Row(
      children: [
        for (var i = 0; i < cells.length; i++) ...[
          if (i > 0) const SizedBox(width: ZSpace.sm),
          Expanded(flex: widths[i], child: cells[i]),
        ],
      ],
    );
  }
}
