import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../../admin/access.dart';
import '../../catalog/catalog_api.dart';
import '../../clients/client_directory_api.dart';
import '../../realtime/live.dart';
import '../localization/admin_strings.dart';
import '../localization/people_loc.dart';
import '../paged_view.dart';
import '../people_v31.dart';
import 'client_card_screen.dart';
import 'client_dialogs.dart';

/// Right column of the clients frame (127:246337): the selected client's summary. It reads the overview only for a
/// client the operator picked, because that read is audited.
class ClientSidePanel extends StatefulWidget {
  const ClientSidePanel({super.key, required this.access, required this.client});
  final ControlAccess access;
  final ClientRow? client;

  @override
  State<ClientSidePanel> createState() => _ClientSidePanelState();
}

class _ClientSidePanelState extends State<ClientSidePanel> {
  ClientOverview? _overview;
  Object? _error;
  bool _busy = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    if (widget.client != null) _load();
  }

  Future<void> _load() async {
    final subject = widget.client!.subject;
    final generation = ++_generation;
    setState(() {
      _overview = null;
      _error = null;
    });
    try {
      final o = await widget.access.directory!.overview(subject);
      if (!mounted || generation != _generation) return;
      setState(() => _overview = o);
      widget.access.clients?.setBlocked(subject, o.block != null);
    } on Object catch (e) {
      if (mounted && generation == _generation) setState(() => _error = e);
    }
  }

  Future<void> _refreshLive() async {
    if (widget.client == null) return;
    final generation = _generation;
    await silently(() => widget.access.directory!.overview(widget.client!.subject), (o) {
      if (mounted && generation == _generation && !_busy) setState(() => _overview = o);
    });
  }

  Future<void> _open(ClientCardTab tab) async {
    final c = widget.client!;
    await openClientCard(context, widget.access, c.subject, c.displayName, tab: tab);
    if (mounted) await _load();
  }

  Future<void> _toggle(bool block) async {
    final done = await changeClientBlock(
      context,
      widget.access,
      widget.client!.subject,
      block: block,
      onStart: () => setState(() => _busy = true),
    );
    if (!done || !mounted) return;
    setState(() => _busy = false);
    await _load();
  }

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.client, onRefresh: _refreshLive, child: _panel(context));

  Widget _panel(BuildContext context) {
    final a = AdminStrings.of(context);
    final p = PeopleStrings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final c = widget.client;
    if (c == null) {
      return PSidePanel(
        key: const Key('client-panel'),
        children: [Text(p['selectClient'], style: ZV31Text.body.copyWith(color: z.inkMuted))],
      );
    }
    final name = (c.displayName ?? '').trim().isEmpty ? a['cdUnnamed'] : c.displayName!.trim();
    final o = _overview;
    final blocked = o?.block != null;
    final cancelled = o == null
        ? 0
        : o.ordersByStatus.entries.where((e) => e.key.startsWith('cancel')).fold(0, (sum, e) => sum + e.value);
    final tabs = [
      (ClientCardTab.overview, a['cdTabOverview']),
      (ClientCardTab.orders, a['cdTabOrders']),
      if (widget.access.can(Perm.clientsAddressesRead)) (ClientCardTab.addresses, a['cdTabAddresses']),
      (ClientCardTab.reviews, a['cdTabReviews']),
      (ClientCardTab.disputes, a['cdTabDisputes']),
    ];
    return PSidePanel(
      key: const Key('client-panel'),
      footer: o == null || !widget.access.can(Perm.clientsBlock)
          ? null
          : blocked
          ? OutlinedButton(
              key: const Key('panel-unblock'),
              style: outlineButton(context),
              onPressed: _busy ? null : () => _toggle(false),
              child: Text(a['cdUnblock']),
            )
          : FilledButton.icon(
              key: const Key('panel-block'),
              style: dangerSoftButton(context),
              onPressed: _busy ? null : () => _toggle(true),
              icon: const Icon(Icons.block, size: 20),
              label: Text(a['cdBlock']),
            ),
      children: [
        Row(
          children: [
            PAvatar(name: name),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: ZV31Text.title.copyWith(color: z.ink)),
                  Text('ID ${maskedId(c.subject)}', style: muted),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final (tab, label) in tabs)
              PChip(
                key: Key('panel-tab-${tab.name}'),
                label: label,
                selected: tab == ClientCardTab.overview,
                onTap: () => _open(tab),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (_error != null)
          LoadFailure(error: _error!, onRetry: _load)
        else if (o == null)
          const ZSkeleton(height: 160)
        else ...[
          if (blocked) ...[
            Align(alignment: Alignment.centerLeft, child: PTag(tone: PTone.danger, label: a['cdBlockedBadge'])),
            Text('${a['cdReason']}: ${o.block!.reason}', style: muted),
          ],
          PLine(a['cdOrders'], '${o.orders}'),
          PLine(p['done'], '${o.ordersByStatus['completed'] ?? 0}'),
          PLine(p['cancelled'], '$cancelled'),
          PLine(p['reviewsPublished'], '${o.reviews} (${o.publishedReviews})'),
          PLine(a['cdAvgRating'], o.averageRating?.toStringAsFixed(1).replaceAll('.', a.lang == 'en' ? '.' : ',') ?? '—'),
          PLine(p['disputesOpen'], '${o.disputes} (${o.openDisputes})'),
          PLine(a['cdFirstOrder'], shortDate(a.lang, o.firstOrderAt)),
          PLine(a['cdLastOrder'], shortDate(a.lang, o.lastOrderAt)),
        ],
        const SizedBox(height: 8),
        Text('${a['cdPrivacy']} ${p['audit']}', style: muted),
      ],
    );
  }
}
