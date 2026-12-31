import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access.dart';
import '../../clients/client_directory_api.dart';
import '../localization/admin_strings.dart';
import '../localization/people_loc.dart';
import '../paged_view.dart';
import '../people_v31.dart';
import 'client_dialogs.dart';
import 'client_overview.dart';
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
}) => Navigator.of(context).push<void>(
  MaterialPageRoute<void>(
    builder: (_) => ClientCardScreen(access: access, subject: subject, displayName: displayName, initialTab: tab),
  ),
);

/// Client card (010-014): overview, orders, addresses, reviews and disputes tabs, block/unblock with a mandatory
/// reason. Tabs and the block button follow the operator's permissions.
class ClientCardScreen extends StatefulWidget {
  const ClientCardScreen({
    super.key,
    required this.access,
    required this.subject,
    this.displayName,
    this.initialTab = ClientCardTab.overview,
  });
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

  ClientDirectoryApi get _api => widget.access.directory!;

  @override
  void initState() {
    super.initState();
    _load();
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
    final done = await changeClientBlock(
      context,
      widget.access,
      widget.subject,
      block: block,
      onStart: () => setState(() => _busy = true),
    );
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

  Widget _content(ClientCardTab tab) => switch (tab) {
    ClientCardTab.overview =>
      _error != null
          ? LoadFailure(error: _error!, onRetry: _load)
          : _overview == null
          ? const Padding(padding: EdgeInsets.all(ZSpace.md), child: ZSkeleton(height: 96))
          : ClientOverviewTab(overview: _overview!),
    ClientCardTab.orders => ClientOrdersTab(api: _api, subject: widget.subject),
    ClientCardTab.addresses => ClientAddressesTab(api: _api, subject: widget.subject),
    ClientCardTab.reviews => ClientReviewsTab(api: _api, subject: widget.subject),
    ClientCardTab.disputes => ClientDisputesTab(api: _api, subject: widget.subject),
  };

  Widget _header(BuildContext context, AdminStrings a) {
    final z = ZV31.of(context);
    final name = (widget.displayName?.trim().isNotEmpty ?? false)
        ? widget.displayName!
        : (_overview?.displayName?.trim().isNotEmpty ?? false)
        ? _overview!.displayName!
        : a['cdUnnamed'];
    return Row(
      children: [
        IconButton(
          key: const Key('card-back'),
          tooltip: a['cdBack'],
          icon: const ZV31Icon(ZV31Glyph.arrowLeft),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, key: const Key('card-name'), style: ZV31Text.title.copyWith(color: z.ink)),
              Text('ID ${maskedId(widget.subject)}', style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            ],
          ),
        ),
      ],
    );
  }

  /// Tab chips at the start, block state and action at the end.
  Widget _toolbar(BuildContext context, AdminStrings a, List<ClientCardTab> tabs, ClientCardTab tab) {
    final blocked = _overview?.block != null;
    final canBlock = widget.access.can(Perm.clientsBlock) && _overview != null;
    final chips = Wrap(
      spacing: 8,
      children: [
        for (final t in tabs)
          KeyedSubtree(
            key: Key('card-tab-${t.name}'),
            child: PChip(label: _label(a, t), selected: t == tab, onTap: () => setState(() => _tab = t)),
          ),
      ],
    );
    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (blocked)
          PTag(key: const Key('card-blocked'), tone: PTone.danger, label: a['cdBlockedBadge'])
        else if (_overview != null)
          PTag(tone: PTone.success, label: PeopleStrings.of(context)['active']),
        if (canBlock)
          blocked
              ? OutlinedButton(
                  key: const Key('client-unblock'),
                  style: outlineButton(context),
                  onPressed: _busy ? null : () => _toggleBlock(false),
                  child: Text(a['cdUnblock']),
                )
              : FilledButton(
                  key: const Key('client-block'),
                  style: dangerSoftButton(context),
                  onPressed: _busy ? null : () => _toggleBlock(true),
                  child: Text(PeopleStrings.of(context)['blockConfirm']),
                ),
      ],
    );
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 8,
      children: [chips, actions],
    );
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
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.client, onRefresh: _refreshLive, child: PeopleTheme(builder: _screen));

  Widget _screen(BuildContext context) {
    final a = AdminStrings.of(context);
    final tabs = _tabs;
    final tab = tabs.contains(_tab) ? _tab : tabs.first;
    final compact = MediaQuery.sizeOf(context).width < 700;
    final side = compact ? 12.0 : 24.0;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(padding: EdgeInsets.fromLTRB(side - 8, 16, side, 0), child: _header(context, a)),
            Padding(padding: EdgeInsets.fromLTRB(side, 12, side, 0), child: _toolbar(context, a, tabs, tab)),
            const SizedBox(height: 4),
            // PagedView pads its rows by 16.
            Expanded(
              child: Padding(padding: EdgeInsets.symmetric(horizontal: side - ZSpace.md < 0 ? 0 : side - ZSpace.md), child: _content(tab)),
            ),
          ],
        ),
      ),
    );
  }
}
