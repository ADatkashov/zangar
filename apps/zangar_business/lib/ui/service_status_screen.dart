import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../services/services_api.dart';
import 'biz_chrome.dart';
import 'biz_colors.dart';
import 'price_format.dart';
import 'service_archive.dart';
import 'service_cover.dart';
import 'service_deactivation.dart';
import 'service_field.dart';
import 'service_stats_screen.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';

/// Service status (ref 43): cover card with the published pill, the
/// activity switch (deactivation keeps the shared confirmation sheet,
/// ref 44), the publication-period row and 30-day results from the real
/// analytics endpoint (views and orders; «Переходы» has no source and stays
/// «—»). «Удалить услугу» is the soft archive (confirmation, restorable);
/// an archived offer shows a restore action and cannot be switched on. The
/// period row is informational — no scheduling contract exists, hence no
/// chevron.
class ServiceStatusScreen extends StatefulWidget {
  const ServiceStatusScreen({super.key, required this.api, required this.offer, this.categoryName});
  final ServicesApi api;
  final OfferService offer;
  final String? categoryName;

  @override
  State<ServiceStatusScreen> createState() => _ServiceStatusScreenState();
}

class _ServiceStatusScreenState extends State<ServiceStatusScreen> with LiveReload<ServiceStatusScreen> {
  late OfferService _offer = widget.offer;
  ServiceAnalytics? _stats;
  bool _busy = false;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order, RealtimeTopics.membership, RealtimeTopics.application};

  @override
  bool get liveBusy => _busy;

  @override
  Future<void> liveReload() async {
    final offer = (await widget.api.list()).where((o) => o.id == _offer.id).firstOrNull;
    if (!mounted) return;
    if (_busy) return liveMissed();
    setState(() => _offer = offer ?? _offer);
    await _loadStats();
  }

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    try {
      final stats = await widget.api.analytics(_offer.id, days: 30);
      if (mounted) setState(() => _stats = stats);
    } catch (_) {
      // tiles keep «—»
    }
  }

  Future<void> _toggle(bool toActive) async {
    if (_busy) return;
    final s = Strings.of(context);
    if (!toActive && !await confirmDeactivateService(context, _offer)) return;
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      final updated = await widget.api.setActive(_offer.id, active: toActive);
      if (!mounted) return;
      setState(() {
        _offer = updated;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      final archived = e is ServicesApiException && e.serviceArchived;
      setState(() {
        _busy = false;
        if (archived) _offer = _offer.copyWith(archived: true, active: false);
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(archived ? s['svcArchivedLocked'] : s['svcSaveFailed'])));
    }
  }

  /// «Удалить услугу» of ref 43 is the soft archive; restore returns the offer paused.
  Future<void> _archiveOrRestore() async {
    if (_busy) return;
    if (!_offer.archived && !await confirmArchiveService(context, _offer)) return;
    if (!mounted) return;
    setState(() => _busy = true);
    final updated = await runArchiveToggle(context, widget.api, _offer);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (updated != null) _offer = updated;
    });
  }

  Widget _cover(double size) => ServiceCover(url: _offer.imageUrl, size: size);

  Widget _tile(Strings s, IconData icon, String label, String value, Key key) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Expanded(
      child: Container(
        key: key,
        padding: const EdgeInsets.all(ZSpace.md),
        decoration: BoxDecoration(
          color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: BizColors.brand, size: 24),
            const SizedBox(height: ZSpace.xs),
            Text(label, style: theme.textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
            Text(value, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = theme.brightness == Brightness.dark;
    final canWrite = PartnerAccessScope.of(context).canWriteOffers;
    final archived = _offer.archived;
    final active = _offer.active && !archived;
    final pending = _offer.awaitsModeration;
    final note = archived
        ? s['svcArchivedNote']
        : pending
        ? s['svcModerationNote']
        : _offer.rejected
        ? s['svcRejectedNote']
        : active
        ? s['svcActiveNote']
        : s['svcHiddenNote'];
    return Scaffold(
      appBar: BizAppBar(title: Text(s['svcStatusTitle'])),
      body: ListView(
        key: const Key('service-status-screen'),
        padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.lg),
        children: [
          SoftCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _cover(112),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _offer.title,
                        key: const Key('svc-status-title'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      if (widget.categoryName != null) ...[
                        const SizedBox(height: ZSpace.xs),
                        Row(
                          children: [
                            const Icon(Icons.layers_outlined, color: BizColors.brand, size: 18),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                widget.categoryName!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: ZSpace.xs),
                      Text(formatPrice(_offer.priceFrom), style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: ZSpace.sm),
                      ServiceStatePill(
                        key: const Key('svc-status-pill'),
                        live: active && !pending && !_offer.rejected,
                        label: archived
                            ? s['svcStatusArchived']
                            : pending
                            ? s['svcStatusModeration']
                            : _offer.rejected
                            ? s['svcStatusRejected']
                            : active
                            ? s['svcPublishedPill']
                            : s['svcHiddenPill'],
                      ),
                      const SizedBox(height: ZSpace.sm),
                      Text(note, style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          SoftCard(
            child: Row(
              children: [
                const Icon(Icons.power_settings_new, color: BizColors.brand, size: 26),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s['svcActivity'], style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                      Text(s['svcActivitySub'], style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
                    ],
                  ),
                ),
                Switch(
                  key: const Key('svc-status-switch'),
                  value: active,
                  onChanged: _busy || archived || !canWrite ? null : _toggle,
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          SoftCard(
            key: const Key('svc-status-period'),
            child: Row(
              children: [
                const Icon(Icons.event_available_outlined, color: BizColors.brand, size: 26),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s['svcPeriod'], style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                      Text(s['svcAlways'], style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          SoftCard(
            padding: const EdgeInsets.fromLTRB(ZSpace.sm + 2, ZSpace.md, ZSpace.sm + 2, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s['svcResults30'], style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: ZSpace.sm),
                Row(
                  children: [
                    _tile(s, Icons.visibility_outlined, s['svcViews'], _stats == null ? '—' : '${_stats!.views}', const Key('svc-status-views')),
                    const SizedBox(width: ZSpace.sm),
                    _tile(s, Icons.ads_click_outlined, s['svcTransitions'], '—', const Key('svc-status-transitions')),
                    const SizedBox(width: ZSpace.sm),
                    _tile(s, Icons.shopping_cart_outlined, s['svcOrdersTile'], _stats == null ? '—' : '${_stats!.orders}', const Key('svc-status-orders')),
                  ],
                ),
                const SizedBox(height: ZSpace.xs),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    key: const Key('svc-status-open-stats'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => ServiceStatsScreen(api: widget.api, offer: _offer, categoryName: widget.categoryName)),
                    ),
                    icon: const Icon(Icons.chevron_right),
                    iconAlignment: IconAlignment.end,
                    label: Text(s['svcStatsOpen']),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          Container(
            padding: const EdgeInsets.all(ZSpace.md),
            decoration: BoxDecoration(
              color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, color: BizColors.brand, size: 22),
                const SizedBox(width: ZSpace.sm),
                Expanded(child: Text(s['svcStatusNote'], style: theme.textTheme.bodyMedium)),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.lg),
          if (!canWrite)
            const SizedBox.shrink()
          else if (archived)
            FilledButton.icon(
              key: const Key('svc-status-restore'),
              onPressed: _busy ? null : _archiveOrRestore,
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md)),
              icon: const Icon(Icons.unarchive_outlined),
              label: Text(s['svcRestore']),
            )
          else ...[
            FilledButton.icon(
              key: const Key('svc-status-toggle'),
              onPressed: _busy ? null : () => _toggle(!active),
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md)),
              icon: Icon(active ? Icons.pause_circle_outline : Icons.play_circle_outline),
              label: Text(active ? s['svcTempDeactivate'] : s['svcActivateService']),
            ),
            const SizedBox(height: ZSpace.sm),
            OutlinedButton.icon(
              key: const Key('svc-status-archive'),
              onPressed: _busy ? null : _archiveOrRestore,
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md)),
              icon: const Icon(Icons.inventory_2_outlined),
              label: Text(s['svcArchiveService']),
            ),
          ],
        ],
      ),
    );
  }
}
