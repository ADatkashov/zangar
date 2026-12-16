import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog/catalog_api.dart';
import '../disputes/models.dart';
import 'access_denied_screen.dart';
import 'strings.dart';

/// Clients list (ref 130) over `GET /control/clients`: customers who placed orders,
/// with order counts and first/last order activity. Phone, registration date and
/// account status live in Keycloak and are not in this contract — not shown.
class ClientsScreen extends StatefulWidget {
  const ClientsScreen({
    super.key,
    required this.api,
    this.onGoHome,
    this.onGoSettings,
  });
  final CatalogApi api;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  @override
  State<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends State<ClientsScreen> {
  List<ClientRow>? _items;
  Object? _error;
  bool _loading = true;
  String _query = '';
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.api.clients();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (e is ControlApiException && (e.status == 401 || e.forbidden)) {
          _items = null;
        }
        _error = e;
        _loading = false;
      });
    }
  }

  bool _isActive(ClientRow c, DateTime now) =>
      c.lastOrderAt != null &&
      !c.lastOrderAt!.isBefore(now.subtract(const Duration(days: 30)));

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final all = _items;
    final now = DateTime.now();
    final visible = all == null
        ? const <ClientRow>[]
        : [
            for (final c in all)
              if (_query.trim().isEmpty ||
                  '${c.displayName ?? ''} ${c.subject}'.toLowerCase().contains(
                    _query.trim().toLowerCase(),
                  ))
                c,
          ];
    final activeCount = all?.where((c) => _isActive(c, now)).length;
    final newCount = all
        ?.where(
          (c) =>
              c.firstOrderAt != null &&
              !c.firstOrderAt!.isBefore(now.subtract(const Duration(days: 7))),
        )
        .length;
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ZSpace.md,
              ZSpace.md,
              ZSpace.md,
              0,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['tabClients'],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        s['cliSubtitle'],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyMedium?.copyWith(color: z.muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('clients-refresh'),
                  tooltip: s['refresh'],
                  onPressed: _loading ? null : _load,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
          if (all != null)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(
                ZSpace.md,
                ZSpace.md,
                ZSpace.md,
                0,
              ),
              child: Row(
                children: [
                  _kpi(
                    'kpi-clients-total',
                    s['cliTotal'],
                    all.length >= 500 ? '≥${all.length}' : '${all.length}',
                    Icons.people_outline,
                    const Color(0xFF7939E4),
                  ),
                  _kpi(
                    'kpi-clients-active',
                    s['cliActive30'],
                    '$activeCount',
                    Icons.person_add_alt_1_outlined,
                    const Color(0xFF2FA46E),
                  ),
                  _kpi(
                    'kpi-clients-new',
                    s['cliNew7'],
                    '$newCount',
                    Icons.auto_awesome_outlined,
                    const Color(0xFF7939E4),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ZSpace.md,
              ZSpace.md,
              ZSpace.md,
              ZSpace.sm,
            ),
            child: TextField(
              key: const Key('clients-search'),
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: s['cliSearchHint'],
                prefixIcon: const Icon(Icons.search),
                isDense: true,
              ),
            ),
          ),
          Expanded(child: _content(s, visible, now)),
        ],
      ),
    );
  }

  Widget _kpi(
    String key,
    String label,
    String value,
    IconData icon,
    Color tint,
  ) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: ZSpace.md),
      child: SizedBox(
        width: 252,
        child: ZCard(
          key: Key(key),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 21, color: tint),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: t.bodySmall?.copyWith(color: z.muted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      value,
                      style: t.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(Strings s, List<ClientRow> visible, DateTime now) {
    if (_loading && _items == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 4; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: ZSpace.md),
              child: ZSkeleton(height: 72),
            ),
        ],
      );
    }
    final e = _error;
    if (e != null && _items == null) {
      if (e is ControlApiException && e.forbidden) {
        return AccessDeniedScreen(
          key: const Key('forbidden'),
          onHome: widget.onGoHome,
          onSettings: widget.onGoSettings,
        );
      }
      return ZErrorState(
        key: const Key('clients-error'),
        title: s['dirFailed'],
        message: s['dirFailed'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    if (visible.isEmpty) {
      return ZEmptyState(
        key: const Key('clients-empty'),
        title: s['dirClientsEmpty'],
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: LayoutBuilder(
        builder: (context, bounds) {
          final wide =
              bounds.maxWidth >= 700 &&
              MediaQuery.textScalerOf(context).scale(16) <= 20;
          return wide ? _table(s, visible, now) : _cards(s, visible, now);
        },
      ),
    );
  }

  String _name(ClientRow c, Strings s) => (c.displayName ?? '').trim().isEmpty
      ? s['clientNoName']
      : c.displayName!.trim();
  String _initials(ClientRow c) {
    final name = (c.displayName ?? '').trim();
    if (name.isEmpty) return '?';
    final parts = name
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    return (parts.first.substring(0, 1) +
            (parts.length > 1 ? parts[1].substring(0, 1) : ''))
        .toUpperCase();
  }

  Widget _cards(Strings s, List<ClientRow> items, DateTime now) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView.separated(
      key: const Key('clients-list'),
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: items.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
      itemBuilder: (context, i) {
        if (i == items.length) {
          return Text(
            '${s['ordersShown']}: ${items.length}',
            key: const Key('clients-shown'),
            style: t.bodySmall,
          );
        }
        final c = items[i];
        final active = _isActive(c, now);
        return ZCard(
          key: Key('client-${c.subject}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 21,
                    backgroundColor: const Color(0xFF7939E4)
                        .withValues(alpha: 0.14),
                    child: Text(
                      _initials(c),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF7939E4),
                      ),
                    ),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _name(c, s),
                          style: t.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          [
                            if (c.lastOrderAt != null)
                              '${s['clientLast']}: ${formatWhen(s.lang, c.lastOrderAt!)}',
                            '${s['cliThOrders']}: ${c.orders}',
                          ].join(' · '),
                          style: t.bodySmall?.copyWith(color: z.muted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.xs),
              Align(
                alignment: Alignment.centerRight,
                child: ZStatusBadge(
                  kind: active ? ZStatusKind.success : ZStatusKind.neutral,
                  label: active ? s['cliStActive'] : s['cliStInactive'],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _table(Strings s, List<ClientRow> items, DateTime now) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    Widget head(String text, int flex) => Expanded(
      flex: flex,
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: colors.muted,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    Widget cell(String text, int flex, {FontWeight? weight}) => Expanded(
      flex: flex,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: weight),
      ),
    );
    return ListView(
      key: const Key('clients-table'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: ZSpace.sm,
            vertical: ZSpace.sm,
          ),
          child: Row(
            children: [
              head(s['cliThClient'], 34),
              head(s['cliThFirst'], 20),
              head(s['cliThOrders'], 14),
              head(s['cliThLast'], 22),
              head(s['cliThStatus'], 18),
            ],
          ),
        ),
        const Divider(height: 1),
        for (final c in items)
          Padding(
            key: Key('client-${c.subject}'),
            padding: const EdgeInsets.symmetric(
              horizontal: ZSpace.sm,
              vertical: 10,
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 34,
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 17,
                        backgroundColor: const Color(0xFF7939E4)
                            .withValues(alpha: 0.14),
                        child: Text(
                          _initials(c),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF7939E4),
                          ),
                        ),
                      ),
                      const SizedBox(width: ZSpace.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _name(c, s),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium,
                            ),
                            Text(
                              c.subject.length > 12
                                  ? '${c.subject.substring(0, 8)}…'
                                  : c.subject,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                cell(
                  c.firstOrderAt == null
                      ? '—'
                      : formatWhen(s.lang, c.firstOrderAt!),
                  20,
                ),
                cell('${c.orders}', 14, weight: FontWeight.w600),
                cell(
                  c.lastOrderAt == null
                      ? '—'
                      : formatWhen(s.lang, c.lastOrderAt!),
                  22,
                ),
                Expanded(
                  flex: 18,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: ZStatusBadge(
                      kind: _isActive(c, now)
                          ? ZStatusKind.success
                          : ZStatusKind.neutral,
                      label: _isActive(c, now)
                          ? s['cliStActive']
                          : s['cliStInactive'],
                    ),
                  ),
                ),
              ],
            ),
          ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.only(top: ZSpace.sm),
          child: Text(
            '${s['ordersShown']}: ${items.length}',
            key: const Key('clients-shown'),
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}
