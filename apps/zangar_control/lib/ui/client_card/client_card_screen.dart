import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../restrictions/restrictions_api.dart';
import '../restrictions/restrict_dialog.dart';
import '../../admin/access.dart';
import '../../admin/admin_errors.dart';
import '../../clients/client_directory_api.dart';
import '../admins/admin_parts.dart';
import '../admins/operator_dialogs.dart';
import '../localization/admin_strings.dart';
import '../paged_view.dart';
import 'client_overview.dart';
import 'client_tabs.dart';
import '../../realtime/live.dart';

enum _CardTab { overview, orders, addresses, reviews, disputes }

/// Opens the card above the section (full page with Back, as the other detail pages).
Future<void> openClientCard(BuildContext context, ControlAccess access, String subject, String? displayName) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ClientCardScreen(access: access, subject: subject, displayName: displayName),
      ),
    );

/// Client card (010-014): overview, orders, addresses, reviews and disputes tabs, block/unblock with a mandatory
/// reason. Tabs and the block button follow the operator's permissions.
class ClientCardScreen extends StatefulWidget {
  const ClientCardScreen({super.key, required this.access, required this.subject, this.displayName});
  final ControlAccess access;
  final String subject;
  final String? displayName;

  @override
  State<ClientCardScreen> createState() => _ClientCardScreenState();
}

class _ClientCardScreenState extends State<ClientCardScreen> {
  ClientOverview? _overview;
  Object? _error;
  _CardTab _tab = _CardTab.overview;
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

  void _toast(String text) => ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _toggleBlock(bool block) async {
    final a = AdminStrings.of(context);
    RestrictionTerms? terms;
    String? reason;
    if (block) {
      terms = await showRestrictDialog(context, title: a['cdBlock'], confirm: a['cdBlock'], body: a['cdBlockAsk']);
      reason = terms?.reason;
    } else {
      reason = await showReasonDialog(
        context,
        title: a['cdUnblock'],
        body: a['cdUnblockAsk'],
        confirm: a['cdUnblock'],
        label: a['cdReasonRequired'],
        required: true,
      );
    }
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    try {
      if (block) {
        await _api.block(widget.subject, terms!);
      } else {
        await _api.unblock(widget.subject, reason: reason);
      }
      if (!mounted) return;
      widget.access.clients?.setBlocked(widget.subject, block);
      _toast(a[block ? 'cdDoneBlock' : 'cdDoneUnblock']);
    } on Object catch (e) {
      if (mounted) _toast(a[adminErrorKey(e)]);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await _load();
  }

  List<_CardTab> get _tabs => [
    _CardTab.overview,
    _CardTab.orders,
    if (widget.access.can(Perm.clientsAddressesRead)) _CardTab.addresses,
    _CardTab.reviews,
    _CardTab.disputes,
  ];

  String _label(AdminStrings a, _CardTab t) => switch (t) {
    _CardTab.overview => a['cdTabOverview'],
    _CardTab.orders => a['cdTabOrders'],
    _CardTab.addresses => a['cdTabAddresses'],
    _CardTab.reviews => a['cdTabReviews'],
    _CardTab.disputes => a['cdTabDisputes'],
  };

  Widget _content(_CardTab tab) => switch (tab) {
    _CardTab.overview =>
      _error != null
          ? LoadFailure(error: _error!, onRetry: _load)
          : _overview == null
          ? const Padding(padding: EdgeInsets.all(ZSpace.md), child: ZSkeleton(height: 96))
          : ClientOverviewTab(overview: _overview!),
    _CardTab.orders => ClientOrdersTab(api: _api, subject: widget.subject),
    _CardTab.addresses => ClientAddressesTab(api: _api, subject: widget.subject),
    _CardTab.reviews => ClientReviewsTab(api: _api, subject: widget.subject),
    _CardTab.disputes => ClientDisputesTab(api: _api, subject: widget.subject),
  };

  Widget _header(AdminStrings a) {
    final t = Theme.of(context).textTheme;
    final name = (widget.displayName?.trim().isNotEmpty ?? false)
        ? widget.displayName!
        : (_overview?.displayName?.trim().isNotEmpty ?? false)
        ? _overview!.displayName!
        : a['cdUnnamed'];
    final blocked = _overview?.block != null;
    final canBlock = widget.access.can(Perm.clientsBlock) && _overview != null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
      child: Wrap(
        spacing: ZSpace.sm,
        runSpacing: ZSpace.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          InitialsAvatar(name: name, radius: 24),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, key: const Key('card-name'), style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                Text(
                  '${a['cdSubject']}: ${shortId(widget.subject)}',
                  style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted),
                ),
              ],
            ),
          ),
          if (blocked) ZStatusBadge(key: const Key('card-blocked'), kind: ZStatusKind.danger, label: a['cdBlockedBadge']),
          if (canBlock)
            blocked
                ? OutlinedButton(
                    key: const Key('client-unblock'),
                    style: inlineButton,
                    onPressed: _busy ? null : () => _toggleBlock(false),
                    child: Text(a['cdUnblock']),
                  )
                : FilledButton.tonal(
                    key: const Key('client-block'),
                    style: inlineButton,
                    onPressed: _busy ? null : () => _toggleBlock(true),
                    child: Text(a['cdBlock']),
                  ),
        ],
      ),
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
      RealtimeRefresh(topics: LiveTopics.client, onRefresh: _refreshLive, child: _screen(context));

  Widget _screen(BuildContext context) {
    final a = AdminStrings.of(context);
    final tabs = _tabs;
    final tab = tabs.contains(_tab) ? _tab : tabs.first;
    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(ZSpace.sm, ZSpace.xs, ZSpace.sm, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      key: const Key('card-back'),
                      tooltip: a['cdBack'],
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                ),
                _header(a),
                const SizedBox(height: ZSpace.sm),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final t in tabs)
                        KeyedSubtree(
                          key: Key('card-tab-${t.name}'),
                          child: TopTab(label: _label(a, t), selected: t == tab, onTap: () => setState(() => _tab = t)),
                        ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(child: _content(tab)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
