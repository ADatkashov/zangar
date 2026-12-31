import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../services/services_api.dart';
import 'service_archive.dart';
import 'service_deactivation.dart';
import 'service_stats_screen.dart';
import 'service_v31.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';

/// Service status (BZ-V3-099): state badge, views and orders of the last 30 days from the
/// analytics endpoint, and the status changes: pause/resume (pausing keeps the shared
/// confirmation sheet) and the soft archive (confirmation, restorable).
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

  Widget _stat(BuildContext context, String label, int? value, Key key) {
    final z = ZV31.of(context);
    return Expanded(
      child: Container(
        key: key,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(border: Border.all(color: z.divider), borderRadius: BorderRadius.circular(z.radiusControl)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            const SizedBox(height: 4),
            Text(value == null ? '—' : formatCount(value), style: ZV31Text.title.copyWith(color: z.ink)),
            Text(Strings.of(context)['svcDays30'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ServicePage(title: Strings.of(context)['svcStatusTitle'], builder: _body);

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final canWrite = PartnerAccessScope.of(context).canWriteOffers;
    final archived = _offer.archived;
    final active = _offer.active && !archived;
    final note = archived
        ? s['svcArchivedNote']
        : _offer.awaitsModeration
        ? s['svcModerationNote']
        : _offer.rejected
        ? s['svcRejectedNote']
        : active
        ? null
        : s['svcHiddenNote'];
    return ListView(
      key: const Key('service-status-screen'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: KeyedSubtree(key: const Key('svc-status-pill'), child: ServiceStateBadge(offer: _offer)),
        ),
        const SizedBox(height: 8),
        Text(_offer.title, key: const Key('svc-status-title'), maxLines: 2, overflow: TextOverflow.ellipsis, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
        if (note != null) ...[
          const SizedBox(height: 4),
          Text(note, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            _stat(context, s['svcViews'], _stats?.views, const Key('svc-status-views')),
            const SizedBox(width: 12),
            _stat(context, s['svcOrdersTile'], _stats?.orders, const Key('svc-status-orders')),
          ],
        ),
        const SizedBox(height: 8),
        ZV31ListRow(
          key: const Key('svc-status-open-stats'),
          leading: const ServiceTile(Icons.bar_chart),
          title: s['svcStatsOpenRow'],
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => ServiceStatsScreen(api: widget.api, offer: _offer, categoryName: widget.categoryName)),
          ),
        ),
        if (canWrite) ...[
          const SizedBox(height: 16),
          Text(s['svcTransitionsTitle'], style: ZV31Text.section.copyWith(color: z.ink)),
          const SizedBox(height: 8),
          if (archived)
            ZV31ListRow(
              key: const Key('svc-status-restore'),
              leading: const ServiceTile(Icons.unarchive_outlined),
              title: s['svcRestore'],
              onTap: _busy ? null : _archiveOrRestore,
            )
          else ...[
            ZV31ListRow(
              key: const Key('svc-status-toggle'),
              leading: ServiceTile(active ? Icons.visibility_off_outlined : Icons.visibility_outlined),
              title: s[active ? 'svcTempOff' : 'svcActivateService'],
              subtitle: s[active ? 'svcHideRow' : 'svcReturnRow'],
              onTap: _busy ? null : () => _toggle(!active),
            ),
            ZV31ListRow(
              key: const Key('svc-status-archive'),
              leading: const ServiceTile(Icons.delete_outline),
              title: s['svcToArchive'],
              subtitle: s['svcToArchiveHint'],
              onTap: _busy ? null : _archiveOrRestore,
            ),
          ],
        ],
      ],
    );
  }
}
