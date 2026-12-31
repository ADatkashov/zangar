import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import '../admin/access.dart';
import '../catalog/catalog_api.dart';
import '../disputes/models.dart';
import 'access_denied_screen.dart';
import 'client_card/client_card_screen.dart';
import 'clients_kpi.dart';
import 'client_card/client_side_panel.dart';
import 'localization/admin_strings.dart';
import 'localization/people_loc.dart';
import 'people_v31.dart';
import 'strings.dart';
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

  String? _selected;

  VoidCallback? _open(ClientRow c) {
    final access = widget.access;
    if (access?.clients == null) return null;
    return () => openClientCard(context, access!, c.subject, c.displayName);
  }

  Widget _tag(Strings s, ClientRow c, DateTime now) => _blocked(c)
      ? PTag(tone: PTone.danger, label: AdminStrings.of(context)['cdBlockedBadge'])
      : _isActive(c, now)
      ? PTag(tone: PTone.success, label: s['cliStActive'])
      : PTag(tone: PTone.neutral, label: s['cliStInactive']);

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

  void _reset() => _change(() {
    _query = '';
    _search.clear();
    _status = 'filterAll';
    _sort = 'cliThLast';
    _page = 0;
  });

  @override
  Widget build(BuildContext context) => PeopleTheme(
    builder: (context) => LayoutBuilder(builder: (context, bounds) => _screen(context, bounds.maxWidth)),
  );

  Widget _screen(BuildContext context, double width) {
    final s = Strings.of(context);
    final p = PeopleStrings.of(context);
    final z = ZV31.of(context);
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
    final framed = isFramed(context, width);
    final compact = MediaQuery.sizeOf(context).width < 700;
    final side = framed ? 24.0 : 12.0;
    final panel =
        framed && width >= sidePanelFrom && widget.access?.clients != null && widget.access?.directory != null;
    final selected = panel ? rows.where((c) => c.subject == _selected).firstOrNull : null;
    final capped = !_remote && (all?.length ?? 0) >= ServerCaps.clients;
    final filtered = _query.isNotEmpty || _status != 'filterAll' || _sort != 'cliThLast';

    final search = KeyedSubtree(
      key: const Key('clients-search'),
      child: PSearch(
        controller: _search,
        hint: p['searchClient'],
        maxLength: 128,
        onChanged: (v) => _change(() {
          _query = v;
          _page = 0;
        }, delay: true),
      ),
    );
    final chips = [
      PFilterChip(
        key: const Key('clients-status'),
        label: s['cliThStatus'],
        value: _status,
        neutral: 'filterAll',
        options: {for (final k in ['filterAll', 'cliStActive', 'cliStInactive', 'cliNew7']) k: s[k]},
        onSelected: (v) => _change(() {
          _status = v;
          _page = 0;
        }),
      ),
      PFilterChip(
        key: const Key('clients-sort'),
        label: s['cliSort'],
        value: _sort,
        neutral: 'cliThLast',
        options: {for (final k in ['cliThLast', 'cliThFirst', 'cliThOrders', 'cliThClient']) k: s[k]},
        onSelected: (v) => _change(() {
          _sort = v;
          _page = 0;
        }),
      ),
    ];
    final actions = [
      if (filtered)
        IconButton(
          key: const Key('clients-reset'),
          tooltip: s['catReset'],
          icon: const Icon(Icons.filter_alt_off_outlined),
          onPressed: _reset,
        ),
      IconButton(
        key: const Key('clients-refresh'),
        tooltip: s['refresh'],
        onPressed: _loading ? null : _load,
        icon: const Icon(Icons.refresh),
      ),
    ];
    final kpis = all == null
        ? null
        : ClientKpis(
            total: capped ? '≥${all.length}' : '${_result?.total ?? all.length}',
            active: '${capped ? '≥' : ''}$activeCount',
            recent: '${capped ? '≥' : ''}$newCount',
            blocked: widget.access?.clients?.blockedTotal,
          );
    final header = <Widget>[
      // The shell already names the section.
      if (!ShellTitle.above(context))
        Padding(
          padding: EdgeInsets.fromLTRB(side, 16, side, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (MediaQuery.sizeOf(context).width >= 900)
                Text(s['cliTitle'], maxLines: 1, overflow: TextOverflow.ellipsis, style: ZV31Text.title.copyWith(color: z.ink)),
              Text(
                capped ? s['cliCap'] : s['cliSubtitle'],
                key: const Key('cli-subtitle'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ZV31Text.body.copyWith(color: z.inkMuted),
              ),
            ],
          ),
        )
      else if (capped)
        Padding(
          padding: EdgeInsets.fromLTRB(side, 12, side, 0),
          child: Text(s['cliCap'], key: const Key('cli-subtitle'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        ),
      Padding(
        padding: EdgeInsets.fromLTRB(side, framed ? 24 : 12, side, 12),
        child: framed
            ? Row(
                children: [
                  SizedBox(width: 360, child: search),
                  const SizedBox(width: 12),
                  Expanded(child: Wrap(spacing: 8, children: chips)),
                  ...actions,
                ],
              )
            : Row(
                children: [
                  Expanded(child: search),
                  const SizedBox(width: 4),
                  IconButton(
                    key: const Key('clients-filters-toggle'),
                    tooltip: s['cliThStatus'],
                    isSelected: _filtersOpen || filtered,
                    onPressed: () => setState(() => _filtersOpen = !_filtersOpen),
                    icon: const Icon(Icons.tune),
                  ),
                  ...actions,
                ],
              ),
      ),
      if (!framed && _filtersOpen)
        // Keeps the list reachable on short screens.
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * (compact ? 2 : 0.45)),
          child: SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.fromLTRB(side, 0, side, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ?kpis,
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, children: chips),
                ],
              ),
            ),
          ),
        ),
    ];
    final paged = matched > _size;
    final footer = Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              paged
                  ? '${_page * _size + 1}–${_page * _size + rows.length} / $matched'
                  : '${s['ordersShown']}: ${rows.length}',
              key: const Key('clients-shown'),
              style: ZV31Text.caption.copyWith(color: z.inkMuted),
            ),
          ),
          if (paged) ...[
            IconButton(
              key: const Key('clients-prev'),
              tooltip: s['applicationPrevious'],
              style: IconButton.styleFrom(backgroundColor: z.surfaceAlt, minimumSize: const Size(48, 48)),
              onPressed: _page == 0 ? null : () => _change(() => _page--),
              icon: const ZV31Icon(ZV31Glyph.arrowLeft, size: 20),
            ),
            const SizedBox(width: 8),
            IconButton(
              key: const Key('clients-next'),
              tooltip: s['applicationNext'],
              style: IconButton.styleFrom(backgroundColor: z.surfaceAlt, minimumSize: const Size(48, 48)),
              onPressed: (_page + 1) * _size >= matched ? null : () => _change(() => _page++),
              icon: const ZV31Icon(ZV31Glyph.chevronRight, size: 20),
            ),
          ],
        ],
      ),
    );
    final table = ListView(
      key: const Key('clients-list'),
      padding: EdgeInsets.fromLTRB(side, 0, panel ? 0 : side, side),
      children: [
        if (framed && kpis != null) ...[kpis, const SizedBox(height: 12)],
        _table(s, p, rows, now, panel),
        footer,
      ],
    );
    final body = _content(s, rows, now, table);
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // On phones the header scrolls away with the list, so rows stay reachable with the keyboard open.
          if (compact)
            Expanded(
              child: NestedScrollView(
                headerSliverBuilder: (_, _) => [
                  SliverToBoxAdapter(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: header)),
                ],
                body: body,
              ),
            )
          else ...[
            ...header,
            Expanded(
              child: panel && rows.isNotEmpty
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: body),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 24, 24),
                          child: ClientSidePanel(
                            key: ValueKey(selected?.subject),
                            access: widget.access!,
                            client: selected,
                          ),
                        ),
                      ],
                    )
                  : body,
            ),
          ],
        ],
      ),
    );
  }

  Widget _content(Strings s, List<ClientRow> visible, DateTime now, Widget list) {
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
      child: KeyedSubtree(key: ValueKey((_page, _query, _sort, _status)), child: list),
    );
  }

  String _name(ClientRow c, Strings s) => (c.displayName ?? '').trim().isEmpty
      ? s['clientNoName']
      : c.displayName!.trim();

  Widget _table(Strings s, PeopleStrings p, List<ClientRow> items, DateTime now, bool panel) => PTable(
    minWidth: 620,
    columns: [
      pFlex(s['cliThClient']),
      pFixed(s['cliThOrders'], 90),
      pFixed(s['cliThFirst'], 130),
      pFixed(p['colLast'], 120),
      pFixed(s['cliThStatus'], 151),
    ],
    rows: [
      for (final c in items)
        (
          key: Key('client-${c.subject}'),
          // Beside a side panel a tap selects; otherwise it opens the card.
          onTap: panel ? () => setState(() => _selected = c.subject) : _open(c),
          selected: panel && c.subject == _selected,
          cells: [
            PTitleCell(title: Text(_name(c, s)), caption: 'ID ${maskedId(c.subject)}'),
            Text('${c.orders}'),
            Text(shortDate(s.lang, c.firstOrderAt)),
            Text(shortDate(s.lang, c.lastOrderAt)),
            _tag(s, c, now),
          ],
          narrow: PNarrowRow(
            title: Text(_name(c, s)),
            lines: [
              [
                '${c.orders} ${s['cliOrdersUnit']}',
                if (c.lastOrderAt != null) '${s['clientLast']}: ${shortDate(s.lang, c.lastOrderAt)}',
              ].join(' · '),
            ],
            trailing: _tag(s, c, now),
          ),
        ),
    ],
  );
}
