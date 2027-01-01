import '../access/partner_access.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'service_stats_screen.dart';
import 'service_status_screen.dart';
import 'service_v31.dart';
import 'price_format.dart';
import 'service_archive.dart';
import 'service_deactivation.dart';
import 'service_form_screen.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';

/// Read-only service details (BZ-V3-091): cover, state badge, title, facts,
/// description, the status and statistics rows, Edit and Deactivate. Editing
/// itself stays in [ServiceFormScreen]; deactivation keeps the shared
/// confirmation sheet.
class ServiceDetailsScreen extends StatefulWidget {
  const ServiceDetailsScreen({super.key, required this.api, required this.offer});
  final ServicesApi api;
  final OfferService offer;

  @override
  State<ServiceDetailsScreen> createState() => _ServiceDetailsScreenState();
}

class _ServiceDetailsScreenState extends State<ServiceDetailsScreen> with LiveReload<ServiceDetailsScreen> {
  late OfferService _offer = widget.offer;
  List<GalleryImage> _gallery = const [];
  ServiceCategory? _category;
  bool _busy = false;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.membership, RealtimeTopics.application};

  @override
  bool get liveBusy => _busy;

  @override
  Future<void> liveReload() async {
    final offer = (await widget.api.list()).where((o) => o.id == _offer.id).firstOrNull;
    final gallery = await widget.api.gallery(_offer.id);
    if (!mounted) return;
    if (_busy) return liveMissed();
    setState(() {
      _offer = offer ?? _offer;
      _gallery = [for (final g in gallery) if (g.available) g]..sort((a, b) => a.order.compareTo(b.order));
    });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    ServiceCategory? category;
    try {
      for (final c in await widget.api.categories()) {
        if (c.id == _offer.categoryId) category = c;
      }
    } catch (_) {
      // category line stays hidden
    }
    List<GalleryImage> gallery = const [];
    try {
      gallery = [for (final g in await widget.api.gallery(_offer.id)) if (g.available) g]..sort((a, b) => a.order.compareTo(b.order));
    } catch (_) {
      // only the cover is shown
    }
    if (!mounted) return;
    setState(() {
      _gallery = gallery;
      if (category != null) _category = category;
    });
  }

  Future<void> _openEdit() async {
    if (_busy) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ServiceFormScreen(api: widget.api, existing: _offer)),
    );
    if (!mounted) return;
    try {
      final fresh = await widget.api.list();
      for (final o in fresh) {
        if (o.id == _offer.id) setState(() => _offer = o);
      }
    } catch (_) {
      // keep the last known row
    }
    await _load();
  }

  /// Ref 43: the dedicated status screen; on return the offer row is
  /// re-read so a toggle done there shows here immediately.
  Future<void> _openStatus() async {
    if (_busy) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ServiceStatusScreen(api: widget.api, offer: _offer, categoryName: _category?.title(Strings.of(context).lang)),
      ),
    );
    if (!mounted) return;
    try {
      final fresh = await widget.api.list();
      for (final o in fresh) {
        if (o.id == _offer.id) setState(() => _offer = o);
      }
    } catch (_) {
      // keep the last known row
    }
  }

  Future<void> _toggleActive() async {
    if (_busy) return;
    final s = Strings.of(context);
    if (_offer.active && !await confirmDeactivateService(context, _offer)) return;
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await widget.api.setActive(_offer.id, active: !_offer.active);
      if (!mounted) return;
      setState(() {
        _offer = _offer.copyWith(active: !_offer.active);
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      final archived = e is ServicesApiException && e.serviceArchived;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(archived ? s['svcArchivedLocked'] : s['svcSaveFailed'])));
    }
  }

  /// Restores an archived offer; it comes back paused (publishing is an explicit activate).
  Future<void> _restore() async {
    if (_busy) return;
    setState(() => _busy = true);
    final updated = await runArchiveToggle(context, widget.api, _offer);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (updated != null) _offer = updated;
    });
  }

  Future<void> _openStats() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ServiceStatsScreen(api: widget.api, offer: _offer, categoryName: _category?.title(Strings.of(context).lang)),
    ),
  );

  /// The cover of the frame (350 by 160). Without a photo the tile says so and, for a writer, opens the editor.
  Widget _cover(BuildContext context, Strings s, bool canEdit) {
    final z = ZV31.of(context);
    final radius = BorderRadius.circular(z.radiusControl);
    final url = _offer.imageUrl;
    final empty = Material(
      color: z.surfaceAlt,
      borderRadius: radius,
      child: InkWell(
        key: canEdit ? const Key('svc-details-add-photo') : null,
        borderRadius: radius,
        onTap: canEdit && !_busy ? _openEdit : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 160, minWidth: double.infinity),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.image_outlined, size: 32, color: z.inkMuted),
              if (canEdit) Text(s['svcPhotosAdd'], style: ZV31Text.captionStrong.copyWith(color: z.primary)),
            ],
          ),
        ),
      ),
    );
    if (url == null || url.isEmpty) return empty;
    return ClipRRect(
      borderRadius: radius,
      child: Image.network(url, height: 160, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, _, _) => empty),
    );
  }

  /// The other photos of the gallery, only when there is more than the cover.
  Widget _strip(BuildContext context) {
    final z = ZV31.of(context);
    Widget fallback() => Container(width: 72, height: 72, color: z.surfaceAlt, child: Icon(Icons.image_outlined, color: z.inkMuted));
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          for (final image in _gallery)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(z.radiusThumb),
                child: image.url == null || image.url!.isEmpty
                    ? fallback()
                    : Image.network(image.url!, width: 72, height: 72, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback()),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ServicePage(title: Strings.of(context)['svcViewTitle'], builder: _body);

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final category = _category?.title(s.lang);
    final canWrite = PartnerAccessScope.of(context).canWriteOffers;
    // The published state is told by the badge alone; the other states keep their explanation.
    final note = _offer.archived
        ? s['svcArchivedNote']
        : _offer.awaitsModeration
        ? s['svcModerationNote']
        : _offer.rejected
        ? s['svcRejectedNote']
        : null;
    final type = s[switch (_offer.serviceType) {
      ServiceType.home => 'svcTypeHomeVisit',
      ServiceType.office => 'svcTypeOffice',
      ServiceType.both => 'svcTypeBoth',
    }];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        _cover(context, s, canWrite && !_offer.archived),
        const SizedBox(height: 12),
        ServiceStateBadge(key: const Key('svc-details-status'), offer: _offer),
        const SizedBox(height: 8),
        Text(_offer.title, key: const Key('svc-details-title'), style: ZV31Text.title.copyWith(color: z.ink)),
        const SizedBox(height: 4),
        // Category and type are not on the frame; one caption keeps both in view.
        Wrap(children: [
          if (category != null) ...[
            Text(category, key: const Key('svc-details-category'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            Text(' · ', style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ],
          Text(type, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        ]),
        ServiceFactRow(label: s['svcPriceShort'], value: '${s['svcFrom']} ${formatPrice(_offer.priceFrom)}', valueKey: const Key('svc-details-price')),
        ServiceFactRow(label: s['svcDurationShort'], value: '${_offer.slotMinutes} ${s['svcMinutes']}'),
        if (note != null)
          Container(
            key: const Key('svc-details-banner'),
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
            child: Text(note, style: ZV31Text.body.copyWith(color: z.ink)),
          ),
        const SizedBox(height: 12),
        Text(s['svcDescriptionLabel'], style: ZV31Text.section.copyWith(color: z.ink)),
        const SizedBox(height: 8),
        Text(_offer.summary, style: ZV31Text.body.copyWith(color: z.ink)),
        if (_gallery.length > 1) _strip(context),
        const SizedBox(height: 8),
        if (canWrite && !_offer.archived)
          ZV31ListRow(
            key: const Key('svc-details-menu-status'),
            title: s['svcStatusTitle'],
            subtitle: s['svcStatusRowHint'],
            leading: const ServiceTile(Icons.info_outline),
            onTap: _busy ? null : _openStatus,
          ),
        ZV31ListRow(
          key: const Key('svc-details-stats'),
          title: s['svcStatsTitle'],
          leading: const ServiceTile(Icons.bar_chart),
          onTap: _busy ? null : _openStats,
        ),
        if (canWrite) ...[
          const SizedBox(height: 8),
          if (_offer.archived)
            FilledButton(key: const Key('svc-details-restore'), onPressed: _busy ? null : _restore, child: Text(s['svcRestore']))
          else ...[
            FilledButton(key: const Key('svc-details-edit'), onPressed: _busy ? null : _openEdit, child: Text(s['svcEditService'])),
            const SizedBox(height: 4),
            TextButton(
              key: const Key('svc-details-toggle'),
              onPressed: _busy ? null : _toggleActive,
              child: Text(_offer.active ? s['svcDeactivateShort'] : s['svcActivateService']),
            ),
          ],
        ],
      ],
    );
  }
}
