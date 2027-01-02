import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access.dart';
import '../../catalog/catalog_api.dart';
import '../../clients/client_directory_api.dart';
import '../../shell/control_backends.dart';
import '../../shell/shell_page.dart';
import '../localization/admin_strings.dart';
import '../localization/people_loc.dart';
import '../paged_view.dart';
import '../people_v31.dart';
import 'client_dialogs.dart';
import 'client_overview.dart';
import 'client_overview_compact.dart';
import 'client_tabs.dart';
import '../../realtime/live.dart';

enum ClientCardTab { overview, orders, addresses, reviews, disputes }

/// Opens the card above the section (full page with Back, as the other detail pages).
Future<void> openClientCard(
  BuildContext context,
  ControlAccess access,
  String subject,
  String? displayName, {
  ClientCardTab tab = ClientCardTab.overview,
  CatalogApi? catalog,
}) {
  // Read here: a route on the root navigator is not below the widget that carries the clients.
  final cities = catalog ?? context.getInheritedWidgetOfExactType<ControlBackends>()?.catalog;
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => ClientCardScreen(access: access, subject: subject, displayName: displayName, initialTab: tab, catalog: cities),
    ),
  );
}

/// Client card (010-014): overview, orders, addresses, reviews and disputes tabs, block/unblock with a mandatory
/// reason. Tabs and the block button follow the operator's permissions.
class ClientCardScreen extends StatefulWidget {
  const ClientCardScreen({super.key, required this.access, required this.subject, this.displayName, this.initialTab = ClientCardTab.overview, this.catalog});

  /// Names the cities of the orders; without it the slug is shown capitalised.
  final CatalogApi? catalog;
  final ClientCardTab initialTab;
  final ControlAccess access;
  final String subject;
  final String? displayName;

  @override
  State<ClientCardScreen> createState() => _ClientCardScreenState();
}

class _ClientCardScreenState extends State<ClientCardScreen> {
  ClientOverview? _overview;
  Object? _error;
  late ClientCardTab _tab = widget.initialTab;
  bool _busy = false;
  int _generation = 0;

  /// City slug to name.
  Map<String, String> _cities = const {};
  String? _citiesLang;

  ClientDirectoryApi get _api => widget.access.directory!;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadCities(Localizations.localeOf(context).languageCode);
  }

  Future<void> _loadCities(String lang) async {
    final catalog = widget.catalog;
    if (catalog == null || lang == _citiesLang) return;
    _citiesLang = lang;
    await silently(catalog.adminCities, (rows) {
      if (mounted && lang == _citiesLang) setState(() => _cities = {for (final c in rows) c.slug: c.name(lang)});
    });
  }

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() {
      _overview = null;
      _error = null;
    });
    try {
      final o = await _api.overview(widget.subject);
      if (!mounted || generation != _generation) return;
      setState(() => _overview = o);
      widget.access.clients?.setBlocked(widget.subject, o.block != null);
    } on Object catch (e) {
      if (mounted && generation == _generation) setState(() => _error = e);
    }
  }

  Future<void> _toggleBlock(bool block) async {
    final done = await changeClientBlock(context, widget.access, widget.subject, block: block, onStart: () => setState(() => _busy = true));
    if (!done || !mounted) return;
    setState(() => _busy = false);
    await _load();
  }

  List<ClientCardTab> get _tabs => [
    ClientCardTab.overview,
    ClientCardTab.orders,
    if (widget.access.can(Perm.clientsAddressesRead)) ClientCardTab.addresses,
    ClientCardTab.reviews,
    ClientCardTab.disputes,
  ];

  String _label(AdminStrings a, ClientCardTab t) => switch (t) {
    ClientCardTab.overview => a['cdTabOverview'],
    ClientCardTab.orders => a['cdTabOrders'],
    ClientCardTab.addresses => a['cdTabAddresses'],
    ClientCardTab.reviews => a['cdTabReviews'],
    ClientCardTab.disputes => a['cdTabDisputes'],
  };

  Widget _content(ClientCardTab tab, bool phone) => switch (tab) {
    ClientCardTab.overview =>
      _error != null
          ? LoadFailure(error: _error!, onRetry: _load)
          : _overview == null
          ? const Padding(padding: EdgeInsets.all(ZSpace.md), child: ZSkeleton(height: 96))
          : phone
          ? _phoneOverview(_overview!)
          : ClientOverviewTab(overview: _overview!),
    ClientCardTab.orders => ClientOrdersTab(api: _api, subject: widget.subject, cities: _cities),
    ClientCardTab.addresses => ClientAddressesTab(api: _api, subject: widget.subject),
    ClientCardTab.reviews => ClientReviewsTab(api: _api, subject: widget.subject),
    ClientCardTab.disputes => ClientDisputesTab(api: _api, subject: widget.subject),
  };

  Widget _phoneOverview(ClientOverview o) => Builder(
    builder: (context) => ClientOverviewCompact(
      key: ValueKey('overview-${o.orders}-${o.block != null}'),
      api: _api,
      overview: o,
      onOrders: () => setState(() => _tab = ClientCardTab.orders),
      block: o.block == null ? null : ClientBlockCard(block: o.block!),
      action: _blockButton(context),
    ),
  );

  /// [context] must sit under the people theme, not be this state's own.
  Widget? _blockButton(BuildContext context) {
    final o = _overview;
    if (!widget.access.can(Perm.clientsBlock) || o == null) return null;
    return o.block != null
        ? OutlinedButton(
            key: const Key('client-unblock'),
            style: outlineButton(context),
            onPressed: _busy ? null : () => _toggleBlock(false),
            child: Text(AdminStrings.of(context)['cdUnblock']),
          )
        : FilledButton(
            key: const Key('client-block'),
            style: dangerSoftButton(context),
            onPressed: _busy ? null : () => _toggleBlock(true),
            child: Text(PeopleStrings.of(context)['blockConfirm']),
          );
  }

  Widget? _stateTag(AdminStrings a) => _overview == null
      ? null
      : _overview!.block != null
      ? PTag(key: const Key('card-blocked'), tone: PTone.danger, label: a['cdBlockedBadge'])
      : PTag(tone: PTone.success, label: PeopleStrings.of(context)['active']);

  /// 127:252051: the name centred over the masked id and the state.
  Widget _phoneHeader(BuildContext context, AdminStrings a) {
    final z = ZV31.of(context);
    final tag = _stateTag(a);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _back(a),
            Expanded(
              child: Text(
                _name(a),
                key: const Key('card-name'),
                textAlign: TextAlign.center,
                style: ZV31Text.subtitle.copyWith(color: z.ink),
              ),
            ),
            const SizedBox(width: 48),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 0, 0),
          child: Row(
            children: [
              Expanded(
                child: Text('ID ${maskedId(widget.subject)}', style: ZV31Text.body.copyWith(color: z.inkMuted)),
              ),
              ?tag,
            ],
          ),
        ),
      ],
    );
  }

  /// One row of chips; reviews and disputes sit behind «Ещё».
  Widget _phoneTabs(AdminStrings a, List<ClientCardTab> tabs, ClientCardTab tab) {
    const more = [ClientCardTab.reviews, ClientCardTab.disputes];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: 8,
        children: [
          for (final t in tabs.where((t) => !more.contains(t))) _chip(a, t, tab),
          PopupMenuButton<ClientCardTab>(
            key: const Key('card-tab-more'),
            onSelected: (t) => setState(() => _tab = t),
            itemBuilder: (_) => [for (final t in more) PopupMenuItem(key: Key('card-tab-${t.name}'), value: t, child: Text(_label(a, t)))],
            child: IgnorePointer(
              child: PChip(label: a['cdTabMore'], selected: more.contains(tab), onTap: () {}),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(AdminStrings a, ClientCardTab t, ClientCardTab tab) => KeyedSubtree(
    key: Key('card-tab-${t.name}'),
    child: PChip(label: _label(a, t), selected: t == tab, onTap: () => setState(() => _tab = t)),
  );

  Widget _back(AdminStrings a) => IconButton(
    key: const Key('card-back'),
    tooltip: a['cdBack'],
    icon: const ZV31Icon(ZV31Glyph.arrowLeft),
    onPressed: () => Navigator.of(context).maybePop(),
  );

  String _name(AdminStrings a) => (widget.displayName?.trim().isNotEmpty ?? false)
      ? widget.displayName!
      : (_overview?.displayName?.trim().isNotEmpty ?? false)
      ? _overview!.displayName!
      : a['cdUnnamed'];

  Widget _header(BuildContext context, AdminStrings a) {
    final z = ZV31.of(context);
    return Row(
      children: [
        _back(a),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            _name(a),
            key: const Key('card-name'),
            style: ZV31Text.title.copyWith(color: z.ink),
          ),
        ),
      ],
    );
  }

  /// Tab chips at the start, block state and action at the end.
  Widget _toolbar(BuildContext context, AdminStrings a, List<ClientCardTab> tabs, ClientCardTab tab) {
    final chips = Wrap(spacing: 8, children: [for (final t in tabs) _chip(a, t, tab)]);
    final actions = Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [?_stateTag(a), ?_blockButton(context)]);
    return Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 16, runSpacing: 8, children: [chips, actions]);
  }

  Future<void> _refreshLive() {
    final generation = _generation;
    return silently(() => _api.overview(widget.subject), (o) {
      if (!mounted || generation != _generation || _busy) return;
      setState(() {
        _overview = o;
        _error = null;
      });
    });
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: LiveTopics.client,
    onRefresh: _refreshLive,
    child: PeopleTheme(builder: _screen),
  );

  Widget _screen(BuildContext context) {
    final a = AdminStrings.of(context);
    final tabs = _tabs;
    final tab = tabs.contains(_tab) ? _tab : tabs.first;
    final compact = MediaQuery.sizeOf(context).width < 700;
    final side = compact ? 12.0 : 24.0;
    final phone = MediaQuery.sizeOf(context).width < 600;
    return ShellPage(
      title: _name(a),
      backKey: const Key('card-back'),
      builder: (context, inShell) => _body(context, a, tabs, tab, inShell: inShell, side: side, phone: phone),
    );
  }

  Widget _body(
    BuildContext context,
    AdminStrings a,
    List<ClientCardTab> tabs,
    ClientCardTab tab, {
    required bool inShell,
    required double side,
    required bool phone,
  }) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 127:248958: the top bar carries the name, the page starts with the tabs.
            if (!inShell) Padding(padding: EdgeInsets.fromLTRB(side - 8, 16, side, 0), child: phone ? _phoneHeader(context, a) : _header(context, a)),
            Padding(padding: EdgeInsets.fromLTRB(side, inShell ? 24 : 12, side, 0), child: phone ? _phoneTabs(a, tabs, tab) : _toolbar(context, a, tabs, tab)),
            const SizedBox(height: 4),
            // PagedView pads its rows by 16.
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: side - ZSpace.md < 0 ? 0 : side - ZSpace.md),
                child: _content(tab, phone),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
