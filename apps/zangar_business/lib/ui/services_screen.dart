import '../access/partner_access.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'biz_chrome.dart';
import 'service_archive.dart';
import 'service_categories_screen.dart';
import 'service_details_screen.dart';
import 'service_photos.dart';
import 'service_deactivation.dart';
import 'service_form_screen.dart';
import 'service_publication.dart';
import 'service_offer_card.dart';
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
  _SvcFilter _filter = _SvcFilter.all;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(body: _body(s));
  }

  Widget _header(Strings s) => BizHeader(
    title: s['svcMy'],
    subtitle: s['svcManage'],
    trailing: [
      IconButton(
        key: const Key('open-categories'),
        tooltip: s['svcCategories'],
        onPressed: _busy
            ? null
            : () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ServiceCategoriesScreen(api: widget.api),
                  ),
                );
                if (mounted) await _load();
              },
        icon: const Icon(Icons.category_outlined, color: Colors.white),
      ),
      IconButton(
        key: const Key('refresh-services'),
        tooltip: s['refresh'],
        onPressed: _busy ? null : _load,
        icon: const Icon(Icons.refresh, color: Colors.white),
      ),
    ],
    bottom: BizSearchField(
      fieldKey: const Key('services-search'),
      controller: _query,
      hint: s['svcSearch'],
      onChanged: (_) => setState(() {}),
    ),
  );

  Widget _filterChips(Strings s, List<OfferService> offers) {
    final entries = [
      for (final f in _SvcFilter.values)
        (f, s[f.labelKey], offers.where(f.matches).length),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
      child: Row(
        children: [
          for (final (f, label, n) in entries) ...[
            ChoiceChip(
              key: Key('svc-filter-${f.name}'),
              selected: _filter == f,
              showCheckmark: false,
              label: Text('$label $n'),
              labelStyle: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _filter == f
                    ? Colors.white
                    : ZangarColors.of(context).ink,
              ),
              selectedColor: ZangarColors.of(context).primary,
              backgroundColor: ZangarColors.of(context).card,
              side: BorderSide(
                color: _filter == f
                    ? Colors.transparent
                    : ZangarColors.of(context).outline,
              ),
              onSelected: (_) => setState(() => _filter = f),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            const SizedBox(width: ZSpace.sm),
          ],
        ],
      ),
    );
  }

  Widget _body(Strings s) {
    final offers = _list;
    if (_failed && offers == null) {
      return Column(
        children: [
          _header(s),
          Expanded(
            child: ZErrorState(
              key: const Key('services-error'),
              title: s['svcLoadFailed'],
              message: s['loadFailedBody'],
              retryLabel: s['retry'],
              onRetry: _load,
            ),
          ),
        ],
      );
    }
    if (offers == null) {
      return Column(
        children: [
          _header(s),
          const Expanded(child: Center(child: CircularProgressIndicator())),
        ],
      );
    }

    final q = _query.text.trim().toLowerCase();
    final shown = [
      for (final o in offers)
        if (_filter.matches(o) &&
            (q.isEmpty ||
                o.title.toLowerCase().contains(q) ||
                o.summary.toLowerCase().contains(q)))
          o,
    ];
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(child: _header(s)),
                const SliverToBoxAdapter(child: SizedBox(height: ZSpace.sm)),
                if (offers.isNotEmpty)
                  SliverToBoxAdapter(child: _filterChips(s, offers)),
                const SliverToBoxAdapter(child: SizedBox(height: ZSpace.sm)),
                if (_failed)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: ZSpace.md,
                      ),
                      child: Text(
                        s['svcLoadFailed'],
                        style: TextStyle(
                          color: ZangarColors.of(context).danger,
                        ),
                      ),
                    ),
                  ),
                if (offers.isEmpty)
                  SliverToBoxAdapter(
                    child: ZEmptyState(
                      key: const Key('services-empty'),
                      title: s['svcEmptyTitle'],
                      message: s['svcEmptyBody'],
                      actionLabel: s['refresh'],
                      onAction: _load,
                    ),
                  )
                else if (shown.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(ZSpace.lg),
                      child: Text(
                        _filter == _SvcFilter.archive && q.isEmpty
                            ? s['svcEmptyArchive']
                            : s['svcNoMatch'],
                        key: const Key('services-no-match'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
                    sliver: SliverList.separated(
                      itemCount: shown.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: ZSpace.sm),
                      itemBuilder: (_, i) {
                        final offer = shown[i];
                        return ServiceOfferCard(
                          offer: offer,
                          orders: _ordersOf(offer.id),
                          busy: _busy,
                          busyHere: _changingOffer == offer.id,
                          onOpen: () => _openDetails(offer),
                          canWrite: PartnerAccessScope.of(context).canWriteOffers,
                          onEdit: () => _edit(offer),
                          onChangeVisibility: () => _changeVisibility(offer),
                          onArchive: () => _changeArchive(offer),
                          onRestore: () => _changeArchive(offer),
                        );
                      },
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: ZSpace.md)),
              ],
            ),
          ),
        ),
        if (PartnerAccessScope.of(context).canWriteOffers)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ZSpace.md,
            ZSpace.xs,
            ZSpace.md,
            ZSpace.sm,
          ),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const Key('add-service'),
              onPressed: _busy ? null : () => _edit(),
              icon: const Icon(Icons.add),
              label: Text(s['svcAdd']),
            ),
          ),
        ),
      ],
    );
  }
}

/// Filters partition the list: archived offers live only under [archive]; the others split
/// into waiting-for-moderation, in-catalog and hidden/rejected.
enum _SvcFilter {
  all('svcFilterAll'),
  active('svcFilterActive'),
  inactive('svcFilterInactive'),
  moderation('svcFilterModeration'),
  archive('svcFilterArchive');

  const _SvcFilter(this.labelKey);
  final String labelKey;

  bool matches(OfferService o) => switch (this) {
    all => !o.archived,
    active => !o.archived && o.active && !o.rejected && !o.awaitsModeration,
    inactive => !o.archived && (!o.active || o.rejected) && !o.awaitsModeration,
    moderation => !o.archived && o.awaitsModeration,
    archive => o.archived,
  };
}
