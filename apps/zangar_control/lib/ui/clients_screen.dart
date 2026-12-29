import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import '../admin/access.dart';
import '../catalog/catalog_api.dart';
import '../disputes/models.dart';
import 'access_denied_screen.dart';
import 'client_card/client_card_screen.dart';
import 'clients_kpi.dart';
import 'localization/admin_strings.dart';
import 'strings.dart';
import 'v2_list.dart';
import '../shell/shell_layout.dart';
import '../net/server_caps.dart';

/// Clients list (ref 130) over `GET /control/clients`: customers who placed orders,
/// with order counts and first/last order activity. Phone, registration date and
/// account status live in Keycloak and are not in this contract — not shown.
class ClientsScreen extends StatefulWidget {
  const ClientsScreen({
    super.key,
    required this.api,
    this.onGoHome,
    this.onGoSettings,
    this.access,
  });
  final CatalogApi api;

  /// Operator permissions; the client card and the blocked badge appear only when the operator may read clients.
  final ControlAccess? access;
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
  bool _filtersOpen = false;
  static const _size = 10;
  String _status = 'filterAll';
  String _sort = 'cliThLast';
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.access?.addListener(_onAccess);
    widget.access?.clientLink?.addListener(_onAccess);
    _onAccess();
    _load();
  }

  void _onAccess() {
    widget.access?.clients?.ensureLoaded();
    if (mounted) setState(() {});
  }

  bool _blocked(ClientRow c) => widget.access?.clients?.isBlocked(c.subject) ?? false;

  VoidCallback? _open(ClientRow c) {
    final access = widget.access;
    if (access?.clients == null) return null;
    return () => openClientCard(context, access!, c.subject, c.displayName);
  }

  (ZStatusKind, String) _badge(Strings s, ClientRow c, DateTime now) => _blocked(c)
      ? (ZStatusKind.danger, AdminStrings.of(context)['cdBlockedBadge'])
      : _isActive(c, now)
      ? (ZStatusKind.success, s['cliStActive'])
      : (ZStatusKind.neutral, s['cliStInactive']);

  @override
  void dispose() {
    widget.access?.removeListener(_onAccess);
    widget.access?.clientLink?.removeListener(_onAccess);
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
    final header = <Widget>[
      // The V2 shell already names the section; refresh then sits beside the search.
      if (!ShellTitle.above(context))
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
                  if (MediaQuery.sizeOf(context).width >= 900)
                    Text(s['cliTitle'], maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: t.titleLarge?.copyWith(fontSize: wide ? 32 : null, fontWeight: FontWeight.w800)),
                  Text(
                    all != null && !_remote && all.length >= ServerCaps.clients
                        ? s['cliCap']
                        : s['cliSubtitle'],
                    key: const Key('cli-subtitle'),
                    maxLines: 2,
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
      V2SearchRow(
        search: TextField(
          key: const Key('clients-search'),
          controller: _search,
          maxLength: 128,
          onChanged: (v) => _change(() {
            _query = v;
            _page = 0;
          }, delay: true),
          decoration: InputDecoration(counterText: '', hintText: s['cliSearchHint'], prefixIcon: const Icon(Icons.search), isDense: true),
        ),
        toggleKey: const Key('clients-filters-toggle'),
        open: _filtersOpen,
        onToggle: () => setState(() => _filtersOpen = !_filtersOpen),
        filtered: _status != 'filterAll' || _sort != 'cliThLast',
        trailing: [
          if (_query.isNotEmpty || _status != 'filterAll' || _sort != 'cliThLast')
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
          if (ShellTitle.above(context))
            IconButton(key: const Key('clients-refresh'), tooltip: s['refresh'], onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      if (_filtersOpen)
        V2MorePanel(
          children: [
            if (all != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, 0),
                child: ClientKpis(
                  total: !_remote && all.length >= ServerCaps.clients ? '≥${all.length}' : '${_result?.total ?? all.length}',
                  active: '${!_remote && all.length >= ServerCaps.clients ? '≥' : ''}$activeCount',
                  recent: '${!_remote && all.length >= ServerCaps.clients ? '≥' : ''}$newCount',
                  blocked: widget.access?.clients?.blockedTotal,
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(ZSpace.md),
              child: Wrap(
                spacing: ZSpace.xs,
                runSpacing: ZSpace.xs,
                children: [
                  menu('clients-status', 'cliThStatus', _status, ['filterAll', 'cliStActive', 'cliStInactive', 'cliNew7'], Icons.filter_list, (v) => _status = v),
                  menu('clients-sort', 'cliSort', _sort, ['cliThLast', 'cliThFirst', 'cliThOrders', 'cliThClient'], Icons.sort, (v) => _sort = v),
                ],
              ),
            ),
          ],
        ),
    ];
    final pager = matched > _size
        ? Row(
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
            )
        : null;
    final compact = MediaQuery.sizeOf(context).width < 700;
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // On phones the header and KPI scroll away with the list, so rows stay reachable with the keyboard open.
          if (compact)
            Expanded(
              child: NestedScrollView(
                headerSliverBuilder: (_, _) => [
                  SliverToBoxAdapter(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: header)),
                ],
                body: _content(s, rows, now),
              ),
            )
          else ...[
            ...header,
            Expanded(child: _content(s, rows, now)),
          ],
          ?pager,
        ],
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
      child: KeyedSubtree(key: ValueKey((_page, _query, _sort, _status)), child: _cards(s, visible, now)),
    );
  }

  String _name(ClientRow c, Strings s) => (c.displayName ?? '').trim().isEmpty
      ? s['clientNoName']
      : c.displayName!.trim();
  /// Control Design V2: person tile, name, number of orders and a chevron; a pill only for what needs attention.
  Widget _cards(Strings s, List<ClientRow> items, DateTime now) {
    final t = Theme.of(context).textTheme;
    return ListView.separated(
      key: const Key('clients-list'),
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.md),
      itemCount: items.length + 1,
      separatorBuilder: (_, _) => const SizedBox.shrink(), // the rows carry their own gap
      itemBuilder: (context, i) {
        if (i == items.length) {
          return Text('${s['ordersShown']}: ${items.length}', key: const Key('clients-shown'), style: t.bodySmall);
        }
        final c = items[i];
        final badge = _badge(s, c, now);
        return V2Row(
          key: Key('client-${c.subject}'),
          onTap: _open(c),
          leading: const IconTile(icon: Icons.person_outline),
          title: _name(c, s),
          subtitle: [
            '${c.orders} ${s['cliOrdersUnit']}',
            if (c.lastOrderAt != null) '${s['clientLast']}: ${formatWhen(s.lang, c.lastOrderAt!)}',
          ].join(' · '),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [ZStatusBadge(kind: badge.$1, label: badge.$2), const RowChevron()],
          ),
        );
      },
    );
  }
}
