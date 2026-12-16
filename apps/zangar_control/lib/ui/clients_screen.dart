import 'dart:async';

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
  ClientPage? _result;
  int _generation = 0;
  Timer? _debounce;
  bool _legacy = false;
  bool get _remote => !_legacy && widget.api is ClientPageApi;

  void _change(VoidCallback update, {bool delay = false}) {
    setState(update);
    if (!_remote) return;
    _debounce?.cancel();
    _generation++;
    setState(() {
      _items = null;
      _result = null;
      _loading = true;
      _error = null;
    });
    if (delay) {
      _debounce = Timer(const Duration(milliseconds: 300), _load);
    } else {
      _load();
    }
  }

  Object? _error;
  bool _loading = true;
  String _query = '';
  int _page = 0;
  static const _size = 10;
  String _status = 'filterAll';
  String _sort = 'cliThLast';
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      ClientPage? result;
      if (_remote) {
        try {
          result = await (widget.api as ClientPageApi).clientPage(
            query: _query.trim(),
            offset: _page * _size,
            limit: _size,
            activity: switch (_status) {
              'cliStActive' => 'active',
              'cliStInactive' => 'inactive',
              'cliNew7' => 'recent',
              _ => 'all',
            },
            sort: switch (_sort) {
              'cliThOrders' => 'orders',
              'cliThFirst' => 'first',
              'cliThClient' => 'name',
              _ => 'last',
            },
          );
        } on ControlApiException catch (e) {
          if (!mounted || generation != _generation) return;
          if (!e.notFound) rethrow;
          _legacy = true;
          _page = 0;
        }
      }
      final items = result?.items ?? await widget.api.clients();
      if (!mounted || generation != _generation) return;
      if (result != null && _page > 0 && items.isEmpty) {
        _page = 0;
        return await _load();
      }
      setState(() {
        _items = items;
        _result = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = null;
        _result = null;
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
    final query = _query.trim().toLowerCase();
    final visible = _remote || all == null
        ? <ClientRow>[]
        : [
            for (final c in all)
              if ((_status == 'filterAll' ||
                      (_status == 'cliStActive' && _isActive(c, now)) ||
                      (_status == 'cliStInactive' && !_isActive(c, now)) ||
                      (_status == 'cliNew7' &&
                          c.firstOrderAt != null &&
                          !c.firstOrderAt!.isBefore(
                            now.subtract(const Duration(days: 7)),
                          ))) &&
                  (query.isEmpty ||
                      '${c.displayName ?? ''} ${c.subject}'
                          .toLowerCase()
                          .contains(query)))
                c,
          ];
    int recent(DateTime? a, DateTime? b) => a == null
        ? (b == null ? 0 : 1)
        : b == null
        ? -1
        : b.compareTo(a);
    visible.sort((a, b) {
      final order = switch (_sort) {
        'cliThClient' => _name(
          a,
          s,
        ).toLowerCase().compareTo(_name(b, s).toLowerCase()),
        'cliThOrders' => b.orders.compareTo(a.orders),
        'cliThFirst' => recent(a.firstOrderAt, b.firstOrderAt),
        _ => recent(a.lastOrderAt, b.lastOrderAt),
      };
      return order == 0 ? a.subject.compareTo(b.subject) : order;
    });
    final matched = _result?.matched ?? visible.length;
    final rows =
        _result?.items ?? visible.skip(_page * _size).take(_size).toList();
    final wide =
        MediaQuery.sizeOf(context).width >= 1180 &&
        MediaQuery.textScalerOf(context).scale(16) <= 20;
    Widget menu(
      String key,
      String label,
      String current,
      List<String> options,
      IconData icon,
      ValueChanged<String> select,
    ) {
      return PopupMenuButton<String>(
        key: Key(key),
        tooltip: '${s[label]} · ${s[current]}',
        initialValue: current,
        onSelected: (value) => _change(() {
          select(value);
          _page = 0;
        }),
        itemBuilder: (_) => [
          for (final option in options)
            PopupMenuItem(value: option, child: Text(s[option])),
        ],
        child: Container(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          decoration: BoxDecoration(
            color: z.card,
            border: Border.all(color: z.outline),
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 20,
                color: current == options.first ? z.muted : z.primary,
              ),
              if (wide) ...[
                const SizedBox(width: 8),
                Text(s[current]),
                const Icon(Icons.expand_more, size: 18),
              ],
            ],
          ),
        ),
      );
    }

    final activeCount =
        _result?.active ?? all?.where((c) => _isActive(c, now)).length;
    final newCount =
        _result?.recent ??
        all
            ?.where(
              (c) =>
                  c.firstOrderAt != null &&
                  !c.firstOrderAt!.isBefore(
                    now.subtract(const Duration(days: 7)),
                  ),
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
                        s['cliTitle'],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleLarge?.copyWith(
                          fontSize: wide ? 32 : null,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        all != null && !_remote && all.length >= 500
                            ? s['cliCap']
                            : s['cliSubtitle'],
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
            LayoutBuilder(
              builder: (context, bounds) {
                final width =
                    ((bounds.maxWidth - ZSpace.md * 2) / 3 - ZSpace.md).clamp(
                      252.0,
                      double.infinity,
                    );
                return SingleChildScrollView(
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
                        width,
                        'kpi-clients-total',
                        s['cliTotal'],
                        !_remote && all.length >= 500
                            ? '≥${all.length}'
                            : '${_result?.total ?? all.length}',
                        Icons.people_outline,
                        const Color(0xFF7939E4),
                      ),
                      _kpi(
                        width,
                        'kpi-clients-active',
                        s['cliActive30'],
                        '${!_remote && all.length >= 500 ? '≥' : ''}$activeCount',
                        Icons.person_add_alt_1_outlined,
                        const Color(0xFF2FA46E),
                      ),
                      _kpi(
                        width,
                        'kpi-clients-new',
                        s['cliNew7'],
                        '${!_remote && all.length >= 500 ? '≥' : ''}$newCount',
                        Icons.auto_awesome_outlined,
                        const Color(0xFF7939E4),
                      ),
                    ],
                  ),
                );
              },
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ZSpace.md,
              ZSpace.md,
              ZSpace.md,
              ZSpace.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('clients-search'),
                    controller: _search,
                    maxLength: 128,
                    onChanged: (v) => _change(() {
                      _query = v;
                      _page = 0;
                    }, delay: true),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: s['cliSearchHint'],
                      prefixIcon: const Icon(Icons.search),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                menu(
                  'clients-status',
                  'cliThStatus',
                  _status,
                  ['filterAll', 'cliStActive', 'cliStInactive', 'cliNew7'],
                  Icons.filter_list,
                  (v) => _status = v,
                ),
                const SizedBox(width: 8),
                menu(
                  'clients-sort',
                  'cliSort',
                  _sort,
                  ['cliThLast', 'cliThFirst', 'cliThOrders', 'cliThClient'],
                  Icons.sort,
                  (v) => _sort = v,
                ),
                IconButton(
                  key: const Key('clients-reset'),
                  tooltip: s['catReset'],
                  icon: const Icon(Icons.filter_alt_off_outlined),
                  onPressed: () => _change(() {
                    _query = '';
                    _search.clear();
                    _status = 'filterAll';
                    _sort = 'cliThLast';
                    _page = 0;
                  }),
                ),
              ],
            ),
          ),
          Expanded(child: _content(s, rows, now)),
          if (matched > _size)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  key: const Key('clients-prev'),
                  tooltip: s['applicationPrevious'],
                  onPressed: _page == 0 ? null : () => _change(() => _page--),
                  icon: const Icon(Icons.chevron_left),
                ),
                Flexible(
                  child: Text(
                    '${_page * _size + 1}–${_page * _size + rows.length} / $matched',
                  ),
                ),
                IconButton(
                  key: const Key('clients-next'),
                  tooltip: s['applicationNext'],
                  onPressed: (_page + 1) * _size >= matched
                      ? null
                      : () => _change(() => _page++),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _kpi(
    double width,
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
        width: width,
        child: ZCard(
          key: Key(key),
          padding: EdgeInsets.symmetric(
            horizontal: 16,
            vertical: width > 290 ? 28 : 16,
          ),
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
          return KeyedSubtree(
            key: ValueKey((_page, _query, _sort, _status)),
            child: wide ? _table(s, visible, now) : _cards(s, visible, now),
          );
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
        Container(
          decoration: BoxDecoration(
            color: colors.primary.withValues(alpha: .07),
            borderRadius: BorderRadius.circular(8),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: ZSpace.sm,
            vertical: 12,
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
