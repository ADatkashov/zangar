import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../catalog/catalog_api.dart';
import '../orders/orders_api.dart';
import '../orders/orders_page_api.dart';
import '../partners/partners_api.dart';
import '../partners/performance.dart';
import '../ui/client_card/client_card_screen.dart';
import '../ui/company_card_screen.dart';
import '../ui/order_detail_screen.dart';
import '../ui/order_presentation.dart';
import '../ui/orders_rows_views.dart';
import '../ui/orders_segments.dart';

import '../ui/performance_screen.dart';
import '../ui/specialist_history.dart';
import '../ui/specialist_profile.dart';
import '../ui/strings.dart';
import 'control_backends.dart';
import 'control_destination.dart';

/// At most this many rows per group: the search leads to a record, the sections list them.
const _limit = 5;

class _Hit {
  const _Hit(this.id, this.glyph, this.title, this.subtitle, this.open);
  final String id;
  final ZV31Glyph glyph;
  final String title;
  final String subtitle;
  final VoidCallback? open;
}

/// The phone tab «Поиск» (Figma 127:253973) over the reads the console already has: orders by the server's `q`, the
/// client directory, companies and specialists by name. A group the operator may not read is not shown.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.orders, this.catalog, required this.partners, this.access});
  final ControlOrdersApi? orders;
  final CatalogApi? catalog;
  final PartnersApi partners;
  final ControlAccess? access;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _query = TextEditingController();
  Timer? _debounce;
  int _generation = 0;
  String _asked = '';

  /// Per group: null while loading; a failed read is an error value.
  final Map<String, AsyncSnapshot<List<_Hit>>> _groups = {};

  /// The company and specialist directories have no search parameter: read once and match by name.
  Future<List<Partner>>? _partners;
  Future<List<GlobalSpecialist>>? _specialists;

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(value.trim()));
  }

  void _search(String query) {
    if (!mounted || query == _asked) return;
    _asked = query;
    final generation = ++_generation;
    setState(_groups.clear);
    if (query.isEmpty) return;
    final sources = <String, Future<List<_Hit>> Function(String)>{
      if (widget.catalog != null && AccessScope.can(context, Perm.clientsRead)) 'searchClients': _findClients,
      if (widget.orders != null && AccessScope.can(context, Perm.ordersRead)) 'searchOrders': _findOrders,
      if (AccessScope.can(context, Perm.ordersRead)) 'searchPeople': _findPeople,
    };
    for (final MapEntry(key: group, value: find) in sources.entries) {
      _groups[group] = const AsyncSnapshot.waiting();
      find(query).then(
        (hits) {
          if (mounted && generation == _generation) {
            setState(() => _groups[group] = AsyncSnapshot.withData(ConnectionState.done, hits));
          }
        },
        onError: (Object e) {
          if (mounted && generation == _generation) {
            setState(() => _groups[group] = AsyncSnapshot.withError(ConnectionState.done, e));
          }
        },
      );
    }
    setState(() {});
  }

  void _retry() {
    final query = _asked;
    _asked = '';
    _partners = null;
    _specialists = null;
    _search(query);
  }

  bool _named(String query, Iterable<String?> names) =>
      names.any((n) => n != null && n.toLowerCase().contains(query.toLowerCase()));

  Future<List<_Hit>> _findOrders(String query) async {
    final api = widget.orders!;
    final paged = ControlBackends.maybeOf(context)?.ordersPage;
    final List<(ControlOrder, String?)> found = paged != null
        ? [for (final r in (await paged.page(query: query, size: _limit)).items) (r.toOrder(), r.clientName)]
        : [
            for (final o in (await api.list()).where((o) => orderMatchesQuery(o, query)).take(_limit)) (o, null),
          ];
    if (!mounted) return const [];
    final s = Strings.of(context);
    return [
      for (final (order, client) in found)
        _Hit(
          'search-order-${order.id}',
          ZV31Glyph.clipboard,
          [if (order.orderNumber.isNotEmpty) '№${order.orderNumber}', order.serviceTitle].join(' · '),
          [?client, order.partnerName, orderStatusLabel(s, order.status)].join(' · '),
          () => _openOrder(order, paged),
        ),
    ];
  }

  /// The paged row lacks the map point and the payment: the full record is read first, as the order list does.
  Future<void> _openOrder(ControlOrder row, OrdersPageApi? paged) async {
    final api = widget.orders!;
    var order = row;
    try {
      order = (await api.list()).where((o) => o.id == row.id).firstOrNull ?? row;
    } on Object {
      // the row itself is what there is
    }
    if (!mounted) return;
    final Object? extras = paged;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        settings: ControlDestination.orderRoute(order.id),
        builder: (_) => OrderDetailScreen(order: order, api: api, extrasApi: extras is OrderExtrasApi ? extras : null),
      ),
    );
  }

  Future<List<_Hit>> _findClients(String query) async {
    final api = widget.catalog!;
    List<ClientRow>? rows;
    if (api is ClientPageApi) {
      try {
        rows = (await (api as ClientPageApi).clientPage(query: query, offset: 0, limit: _limit, activity: 'all', sort: 'last')).items;
      } on Object {
        rows = null; // an older server has no paged directory: the whole list below answers
      }
    }
    rows ??= [
      for (final c in await api.clients())
        if (_named(query, [c.displayName, c.subject])) c,
    ];
    if (!mounted) return const [];
    final s = Strings.of(context);
    final access = widget.access;
    return [
      for (final c in rows.take(_limit))
        _Hit(
          'search-client-${c.subject}',
          ZV31Glyph.user,
          c.displayName ?? '—',
          'ID ${_short(c.subject)} · ${s['searchOrderCount']}: ${c.orders}',
          access?.clients == null ? null : () => openClientCard(context, access!, c.subject, c.displayName),
        ),
    ];
  }

  static String _short(String id) => id.length <= 10 ? id : '${id.substring(0, 4)}…${id.substring(id.length - 4)}';

  Future<List<_Hit>> _findPeople(String query) async {
    final partners = await (_partners ??= widget.partners.partners());
    final specialists = await (_specialists ??= widget.partners.controlSpecialists());
    return [
      for (final p in partners.where((p) => _named(query, [p.name, p.tradeName])).take(_limit))
        _Hit('search-company-${p.id}', ZV31Glyph.store, p.tradeName ?? p.name, p.name, () => _openCompany(p)),
      for (final g in specialists.where((g) => _named(query, [g.name])).take(_limit))
        _Hit('search-specialist-${g.id}', ZV31Glyph.user, g.name, g.partnerName, () => _openSpecialist(g)),
    ];
  }

  void _openCompany(Partner p) => Navigator.of(context).push<void>(
    // Its history, rating and accrual belong to the Companies section, so the card offers none of them here.
    MaterialPageRoute<void>(builder: (_) => CompanyCardScreen(partner: p, partners: widget.partners, actions: const {})),
  );

  /// The profile leaves with «history» or «rating»; both open here as they do from the directory.
  Future<void> _openSpecialist(GlobalSpecialist g) async {
    final exit = await Navigator.of(context).push<SpecialistProfileExit>(
      MaterialPageRoute<SpecialistProfileExit>(
        settings: RouteSettings(name: 'dest:specialist:${g.id}'),
        builder: (_) => SpecialistProfileScreen(
          api: widget.partners,
          orders: widget.orders,
          profileApi: ControlBackends.maybeOf(context)?.specialistProfile,
          initial: g,
        ),
      ),
    );
    if (!mounted || exit == null) return;
    final person = exit.person;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (route) {
          void back() => Navigator.of(route).pop();
          return Scaffold(
            appBar: AppBar(title: Text(person.name)),
            body: exit.rating
                ? PerformanceScreen(
                    api: widget.partners as PerformanceApi,
                    id: person.id,
                    specialist: true,
                    name: person.name,
                    subtitle: person.partnerName,
                    onBack: back,
                    onProfile: back,
                  )
                : SpecialistHistory(specialist: person, api: widget.orders!, onBack: back),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: zangarV31Theme(ZV31Family.work, Theme.of(context).brightness),
    child: Builder(builder: _screen),
  );

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    const nothing = {
      'searchClients': 'searchNoClients',
      'searchOrders': 'searchNoOrders',
      'searchPeople': 'searchNoPeople',
    };
    Widget row(_Hit hit) => ZV31ListRow(
      key: Key(hit.id),
      icon: hit.glyph,
      title: hit.title,
      subtitle: hit.subtitle,
      onTap: hit.open,
    );
    return Material(
      color: Colors.transparent,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          ZV31Search(
            key: const Key('global-search'),
            hint: s['searchHint'],
            clearLabel: s['searchClear'],
            controller: _query,
            onChanged: _changed,
            onSubmitted: (v) => _search(v.trim()),
          ),
          if (_asked.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Text(s['searchStart'], textAlign: TextAlign.center, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            ),
          for (final MapEntry(key: group, value: state) in _groups.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 16, 0, 4),
              child: Semantics(
                header: true,
                child: Text(s[group], style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
              ),
            ),
            if (state.connectionState != ConnectionState.done)
              const ZSkeleton(height: 66)
            else if (state.hasError)
              ZV31ListRow(
                key: Key('$group-failed'),
                icon: ZV31Glyph.errorCircle,
                title: s['searchFailed'],
                subtitle: s['retry'],
                onTap: _retry,
                showChevron: false,
              )
            else if (state.requireData.isEmpty)
              ZV31ListRow(icon: ZV31Glyph.search, title: s['searchNothing'], subtitle: s[nothing[group]!])
            else
              for (final hit in state.requireData) row(hit),
          ],
        ],
      ),
    );
  }
}
