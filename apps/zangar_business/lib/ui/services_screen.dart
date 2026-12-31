import '../access/partner_access.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'service_archive.dart';
import 'service_categories_screen.dart';
import 'service_details_screen.dart';
import 'service_photos.dart';
import 'service_deactivation.dart';
import 'service_form_screen.dart';
import 'service_publication.dart';
import 'service_offer_card.dart';
import 'service_v31.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';

export 'price_format.dart';
export 'service_deactivation.dart';
export 'service_form_screen.dart';
export 'service_edit_screen.dart';
export 'service_publication.dart';

/// The company's offers: create, edit price/texts/hours, remove from or return to the catalog. Everything is read from and written to the server.
class ServicesScreen extends StatefulWidget {
  const ServicesScreen({
    super.key,
    required this.api,
    this.photoPicker,
    this.photoUploader,
  });
  final ServicesApi api;
  final ServicePhotoPicker? photoPicker;
  final ServicePhotoUploader? photoUploader;

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> with LiveReload<ServicesScreen> {
  List<OfferService>? _list;
  bool _failed = false;
  bool _loading = false;
  String? _changingOffer;
  final _orderCounts = <String, Future<int?>>{};

  /// Asked once per visible card; a failure (or a role without access) stays an honest «—».
  Future<int?> _ordersOf(String id) => _orderCounts[id] ??= widget.api
      .serviceStats(id)
      .then<int?>((stats) => stats.ordersTotal)
      .catchError((Object _) => null);

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order, RealtimeTopics.membership, RealtimeTopics.application};

  @override
  bool get liveBusy => _busy;

  @override
  Future<void> liveReload() async {
    final offers = await widget.api.list();
    if (!mounted) return;
    if (_busy) return liveMissed();
    setState(() {
      _orderCounts.clear();
      _list = offers;
      _failed = false;
    });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  bool get _busy => _loading || _changingOffer != null;

  Future<void> _load() async {
    if (_busy) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final offers = await widget.api.list();
      if (!mounted) return;
      setState(() {
        _orderCounts.clear();
        _list = offers;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Ref 40: a card tap opens the read-only details first; editing starts
  /// from there (the card menu still edits directly).
  Future<void> _openDetails(OfferService offer) async {
    if (_busy) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ServiceDetailsScreen(api: widget.api, offer: offer),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _edit([OfferService? offer]) async {
    if (_busy) return;
    final created = await Navigator.of(context).push<OfferService?>(
      MaterialPageRoute<OfferService?>(
        builder: (_) => ServiceFormScreen(
          api: widget.api,
          existing: offer,
          photoPicker: widget.photoPicker,
          photoUploader: widget.photoUploader,
        ),
      ),
    );
    if (!mounted) return;
    final done = created;
    if (done != null) await showServicePublished(context, widget.api, done);
    if (mounted) await _load();
  }

  Future<void> _changeVisibility(OfferService offer) async {
    if (_busy) return;
    final s = Strings.of(context);
    // Hiding an active service is confirmed first; returning it to the catalog is not.
    if (offer.active && !await confirmDeactivateService(context, offer)) return;
    if (!mounted) return;
    setState(() => _changingOffer = offer.id);
    try {
      final updated = await widget.api.setActive(
        offer.id,
        active: !offer.active,
      );
      if (!mounted) return;
      setState(
        () => _list = [
          for (final item in _list!) item.id == updated.id ? updated : item,
        ],
      );
    } catch (e) {
      if (!mounted) return;
      final archived = e is ServicesApiException && e.serviceArchived;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(archived ? s['svcArchivedLocked'] : s['svcSaveFailed'])),
      );
    } finally {
      if (mounted) setState(() => _changingOffer = null);
    }
  }

  /// Archive (soft delete, confirmed first) or restore (returns the offer paused).
  Future<void> _changeArchive(OfferService offer) async {
    if (_busy) return;
    if (!offer.archived && !await confirmArchiveService(context, offer)) return;
    if (!mounted) return;
    setState(() => _changingOffer = offer.id);
    final updated = await runArchiveToggle(context, widget.api, offer);
    if (!mounted) return;
    setState(() {
      _changingOffer = null;
      if (updated != null) {
        _list = [for (final item in _list!) item.id == updated.id ? updated : item];
      }
    });
  }

  final _query = TextEditingController();
  _SvcFilter _filter = _SvcFilter.active;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _openCategories() async {
    if (_busy) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ServiceCategoriesScreen(api: widget.api)),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => ServicePage(
    title: Strings.of(context)['svcTitle'],
    builder: (context) => _body(context, Strings.of(context)),
  );

  Widget _keptNote(Strings s, ZV31 z) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(s['svcArchiveKept'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
  );

  Widget _body(BuildContext context, Strings s) {
    final offers = _list;
    if (offers == null) {
      if (!_failed) return const Center(child: CircularProgressIndicator());
      return ZErrorState(
        key: const Key('services-error'),
        title: s['svcLoadFailed'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }

    final z = ZV31.of(context);
    final canWrite = PartnerAccessScope.of(context).canWriteOffers;
    final archive = _filter == _SvcFilter.archive;
    final q = archive ? '' : _query.text.trim().toLowerCase();
    final shown = [
      for (final o in offers)
        if (_filter.matches(o) && (q.isEmpty || o.title.toLowerCase().contains(q) || o.summary.toLowerCase().contains(q))) o,
    ];
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          if (!archive) ...[
            ServiceSearchField(
              key: const Key('services-search'),
              controller: _query,
              hint: s['svcSearch'],
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
          ],
          if (offers.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final f in _SvcFilter.values) ...[
                    ServiceChip(
                      key: Key('svc-filter-${f.name}'),
                      label: s[f.labelKey],
                      selected: _filter == f,
                      onTap: () => setState(() => _filter = f),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          if (!archive)
            ZV31ListRow(
              key: const Key('open-categories'),
              title: s['svcCategories'],
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusThumb)),
                child: Icon(Icons.grid_view_outlined, size: 20, color: z.ink),
              ),
              onTap: _openCategories,
            ),
          if (_failed) Text(s['svcLoadFailed'], style: ZV31Text.body.copyWith(color: z.dangerFg)),
          if (offers.isEmpty)
            ZEmptyState(
              key: const Key('services-empty'),
              title: s['svcEmptyTitle'],
              message: s['svcEmptyBody'],
              actionLabel: s['refresh'],
              onAction: _load,
            )
          else if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.all(ZSpace.lg),
              child: Text(
                archive ? s['svcEmptyArchive'] : s['svcNoMatch'],
                key: const Key('services-no-match'),
                textAlign: TextAlign.center,
              ),
            )
          else
            for (final (i, offer) in shown.indexed) ...[
              if (i > 0) const Divider(height: 1),
              ServiceOfferRow(
                offer: offer,
                orders: _ordersOf(offer.id),
                busy: _busy,
                busyHere: _changingOffer == offer.id,
                onOpen: () => _openDetails(offer),
                canWrite: canWrite,
                onEdit: () => _edit(offer),
                onChangeVisibility: () => _changeVisibility(offer),
                onArchive: () => _changeArchive(offer),
              ),
              if (archive && i == shown.length - 1) _keptNote(s, z),
              if (archive && canWrite)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: OutlinedButton(
                    key: Key('service-restore-${offer.id}'),
                    onPressed: _busy ? null : () => _changeArchive(offer),
                    child: Text(s['svcRestore']),
                  ),
                ),
            ],
          if (!archive && canWrite)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: FilledButton.icon(
                key: const Key('add-service'),
                onPressed: _busy ? null : () => _edit(),
                icon: const Icon(Icons.add),
                label: Text(s['svcAdd']),
              ),
            ),
        ],
      ),
    );
  }
}

/// Archived offers live only under [archive]. [active] is everything in the catalog or on its way there
/// (the frame lists an offer under moderation among them); [inactive] is hidden or rejected.
enum _SvcFilter {
  active('svcFilterActive'),
  inactive('svcFilterInactive'),
  archive('svcFilterArchive'),
  moderation('svcFilterModeration'),
  all('svcFilterAll');

  const _SvcFilter(this.labelKey);
  final String labelKey;

  bool matches(OfferService o) => switch (this) {
    all => !o.archived,
    active => !o.archived && (o.awaitsModeration || (o.active && !o.rejected)),
    inactive => !o.archived && (!o.active || o.rejected) && !o.awaitsModeration,
    moderation => !o.archived && o.awaitsModeration,
    archive => o.archived,
  };
}
