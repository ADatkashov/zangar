import '../access/partner_access.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'biz_chrome.dart';
import 'biz_colors.dart';
import 'service_status_screen.dart';
import 'price_format.dart';
import 'service_field.dart';
import 'service_archive.dart';
import 'service_deactivation.dart';
import 'service_form_screen.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';

/// Read-only service details (ref 40): hero card with cover/status/title/
/// category/price, gallery row, description and duration rows with edit
/// pencils, the published banner, and Edit / Deactivate actions. Editing
/// itself stays in [ServiceFormScreen]; deactivation keeps the shared
/// confirmation sheet. «Тип услуги» has no backend field and is not shown.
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
      // gallery row shows only the add tile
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

  Widget _cover(double size) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final url = _offer.imageUrl;
    if (url == null || url.isEmpty) {
      return Container(
        width: size,
        height: size,
        color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
        child: const Icon(Icons.handyman_outlined, color: BizColors.brand, size: 36),
      );
    }
    return Image.network(
      url,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stack) => Container(
        width: size,
        height: size,
        color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
        child: const Icon(Icons.handyman_outlined, color: BizColors.brand, size: 36),
      ),
    );
  }

  Widget _thumb(GalleryImage image) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget fallback() => Container(
          width: 84,
          height: 84,
          color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
          child: const Icon(Icons.image_outlined, color: BizColors.brand, size: 28),
        );
    final url = image.url;
    if (url == null || url.isEmpty) return fallback();
    return Image.network(url, width: 84, height: 84, fit: BoxFit.cover, errorBuilder: (context, error, stack) => fallback());
  }

  Widget _coverAndFacts(BuildContext context, Widget facts) {
    final cover = ClipRRect(borderRadius: BorderRadius.circular(16), child: _cover(120));
    if (MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1) < 240) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [cover, const SizedBox(height: ZSpace.md), facts]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [cover, const SizedBox(width: ZSpace.md), Expanded(child: facts)]);
  }

  Widget _row(Strings s, IconData icon, String title, String value, Key editKey) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface, borderRadius: BorderRadius.circular(999)),
            child: Icon(icon, color: BizColors.brand, size: 22),
          ),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                Text(value, style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)),
              ],
            ),
          ),
          if (PartnerAccessScope.of(context).canWriteOffers)
          IconButton(
            key: editKey,
            tooltip: s['svcEditService'],
            onPressed: _busy ? null : _openEdit,
            icon: const Icon(Icons.edit_outlined, color: BizColors.brand, size: 20),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final category = _category?.title(s.lang);
    final live = _offer.active && !_offer.archived && !_offer.awaitsModeration && !_offer.rejected;
    final note = _offer.archived
        ? s['svcArchivedNote']
        : _offer.awaitsModeration
        ? s['svcModerationNote']
        : _offer.rejected
        ? s['svcRejectedNote']
        : _offer.active
        ? s['svcDetailsBanner']
        : null;
    return Scaffold(
      appBar: BizAppBar(
        title: Text(s['svcDetailsTitle']),
        actions: [
          if (PartnerAccessScope.of(context).canWriteOffers && !_offer.archived)
            PopupMenuButton<bool>(
              key: const Key('svc-details-menu'),
              enabled: !_busy,
              icon: const Icon(Icons.more_horiz),
              onSelected: (status) => status ? _openStatus() : _openEdit(),
              itemBuilder: (_) => [
                PopupMenuItem(key: const Key('svc-details-menu-status'), value: true, child: Text(s['svcStatusTitle'])),
                PopupMenuItem(key: const Key('svc-details-menu-edit'), value: false, child: Text(s['svcEditService'])),
              ],
            ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // A narrow screen with large text puts the cover above the facts.
              _coverAndFacts(
                context,
                Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          key: const Key('svc-details-status'),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: live ? BizColors.successSurface : colors.skeleton, borderRadius: BorderRadius.circular(999)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(live ? Icons.check_circle : Icons.info_outline, size: 14, color: live ? BizColors.success : colors.muted),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                              _offer.archived
                                  ? s['svcStatusArchived']
                                  : _offer.awaitsModeration
                                  ? s['svcStatusModeration']
                                  : _offer.rejected
                                  ? s['svcStatusRejected']
                                  : _offer.active
                                  ? s['svcPublishedPill']
                                  : s['svcInactive'],
                              style: theme.textTheme.bodySmall?.copyWith(color: live ? BizColors.success : colors.muted, fontWeight: FontWeight.w700),
                            ),
                            ),
                          ]),
                        ),
                        const SizedBox(height: ZSpace.xs),
                        Text(_offer.title, key: const Key('svc-details-title'), style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                        if (category != null) ...[
                          const SizedBox(height: ZSpace.xs),
                          Row(children: [
                            const Icon(Icons.layers_outlined, color: BizColors.brand, size: 18),
                            const SizedBox(width: 4),
                            Flexible(child: Text(category, key: const Key('svc-details-category'), style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted))),
                          ]),
                        ],
                        const SizedBox(height: ZSpace.xs),
                        Text(formatPrice(_offer.priceFrom), key: const Key('svc-details-price'), style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                      ],
                    ),
              ),
              const SizedBox(height: ZSpace.md),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final image in _gallery)
                      Padding(
                        padding: const EdgeInsets.only(right: ZSpace.sm),
                        child: ClipRRect(borderRadius: BorderRadius.circular(14), child: _thumb(image)),
                      ),
                    Material(
                      color: dark ? BizColors.brandSurfaceDark : BizColors.brandTrack,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        key: const Key('svc-details-add-photo'),
                        borderRadius: BorderRadius.circular(14),
                        onTap: _busy ? null : _openEdit,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 84, minHeight: 84),
                          child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                            const Icon(Icons.add, color: BizColors.brand, size: 26),
                            Text(s['svcPhotosAdd'], textAlign: TextAlign.center, style: theme.textTheme.bodySmall?.copyWith(color: BizColors.brand, fontWeight: FontWeight.w600)),
                          ]),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: ZSpace.md),
        SoftCard(
          child: Column(
            children: [
              _row(s, Icons.description_outlined, s['svcDescriptionLabel'], _offer.summary, const Key('svc-details-edit-description')),
              Divider(height: 1, color: colors.outline.withValues(alpha: 0.5)),
              _row(s, Icons.schedule_outlined, s['svcDurationLabel'], formatServiceDuration(s, _offer.slotMinutes), const Key('svc-details-edit-duration')),
              Divider(height: 1, color: colors.outline.withValues(alpha: 0.5)),
              _row(s, Icons.location_on_outlined, s['svcType'], s[switch (_offer.serviceType) { ServiceType.home => 'svcTypeHomeVisit', ServiceType.office => 'svcTypeOffice', ServiceType.both => 'svcTypeBoth' }], const Key('svc-details-edit-type')),
            ],
          ),
        ),
        if (note != null) ...[
          const SizedBox(height: ZSpace.md),
          Container(
            key: const Key('svc-details-banner'),
            padding: const EdgeInsets.all(ZSpace.md),
            decoration: BoxDecoration(color: dark ? BizColors.brandSurfaceDark : BizColors.brandTrack, borderRadius: BorderRadius.circular(16)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.info_outline, color: BizColors.brand, size: 22),
              const SizedBox(width: ZSpace.sm),
              Expanded(child: Text(note, style: theme.textTheme.bodyMedium)),
            ]),
          ),
        ],
        if (PartnerAccessScope.of(context).canWriteOffers) ...[
        const SizedBox(height: ZSpace.md),
        if (_offer.archived)
          FilledButton.icon(
            key: const Key('svc-details-restore'),
            onPressed: _busy ? null : _restore,
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
            icon: const Icon(Icons.unarchive_outlined),
            label: Text(s['svcRestore']),
          )
        else ...[
        FilledButton.icon(
          key: const Key('svc-details-edit'),
          onPressed: _busy ? null : _openEdit,
          style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          icon: const Icon(Icons.edit_outlined),
          label: Text(s['svcEditService']),
        ),
        const SizedBox(height: ZSpace.sm),
        OutlinedButton.icon(
          key: const Key('svc-details-toggle'),
          onPressed: _busy ? null : _toggleActive,
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: ZSpace.md),
            foregroundColor: BizColors.brand,
            side: const BorderSide(color: BizColors.brand),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          icon: const Icon(Icons.power_settings_new),
          label: Text(_offer.active ? s['svcDeactivateService'] : s['svcActivateService']),
        ),
        ],
        ],
      ]),
    );
  }
}
