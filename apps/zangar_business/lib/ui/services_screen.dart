import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'service_categories_screen.dart';
import 'service_photos.dart';
import 'strings.dart';

String formatPrice(int v) {
  final digits = v.toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(' ');
    out.write(digits[i]);
  }
  return '$out ₸';
}

/// Shows the publication confirmation for a service the server just created.
Future<void> showServicePublished(BuildContext context, ServicesApi api, OfferService offer) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => ServicePublishedScreen(api: api, offer: offer)),
  );
}

/// Confirmation sheet for hiding an active service. The action stays reversible:
/// the service can be returned to the catalog afterwards.
Future<bool> confirmDeactivateService(BuildContext context, OfferService offer) async {
  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _DeactivateServiceSheet(offer: offer),
  );
  return confirmed ?? false;
}

class _DeactivateServiceSheet extends StatelessWidget {
  const _DeactivateServiceSheet({required this.offer});
  final OfferService offer;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(color: colors.danger.withValues(alpha: .12), borderRadius: BorderRadius.circular(ZSpace.radius * 2)),
                child: Icon(Icons.pause_circle_outline, size: 34, color: colors.danger),
              ),
            ),
            const SizedBox(height: ZSpace.md),
            Text(s['svcDeactivateTitle'], key: const Key('svc-deactivate-title'), textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
            const SizedBox(height: ZSpace.xs),
            Text(offer.title, textAlign: TextAlign.center, style: theme.textTheme.titleSmall?.copyWith(color: colors.muted)),
            const SizedBox(height: ZSpace.sm),
            Text(s['svcDeactivateBody'], textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
            const SizedBox(height: ZSpace.lg),
            FilledButton(
              key: const Key('svc-deactivate-confirm'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(s['svcDeactivateConfirm']),
            ),
            const SizedBox(height: ZSpace.sm),
            OutlinedButton(
              key: const Key('svc-deactivate-cancel'),
              onPressed: () => Navigator.pop(context, false),
              child: Text(s['cancel']),
            ),
          ],
        ),
      ),
    );
  }
}

/// The company's offers: create, edit price/texts/hours, remove from or return to the catalog. Everything is read from and written to the server.
class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key, required this.api, this.photoPicker, this.photoUploader});
  final ServicesApi api;
  final ServicePhotoPicker? photoPicker;
  final ServicePhotoUploader? photoUploader;

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  List<OfferService>? _list;
  bool _failed = false;
  bool _loading = false;
  String? _changingOffer;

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
      setState(() => _list = offers);
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit([OfferService? offer]) async {
    if (_busy) return;
    final created = await Navigator.of(context).push<OfferService?>(
      MaterialPageRoute<OfferService?>(
        builder: (_) => ServiceFormScreen(api: widget.api, existing: offer, photoPicker: widget.photoPicker, photoUploader: widget.photoUploader),
      ),
    );
    if (!mounted) return;
    if (created != null) await showServicePublished(context, widget.api, created);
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
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s['svcSaveFailed'])));
    } finally {
      if (mounted) setState(() => _changingOffer = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: Icon(
          Icons.business_outlined,
          color: theme.colorScheme.primary,
        ),
        leadingWidth: 48,
        titleSpacing: 0,
        title: Text(
          'ZANGAR Business',
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            key: const Key('open-categories'),
            tooltip: s['svcCategories'],
            onPressed: _busy
                ? null
                : () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => ServiceCategoriesScreen(api: widget.api)),
                    );
                    if (mounted) await _load();
                  },
            icon: const Icon(Icons.category_outlined),
          ),
          IconButton(
            key: const Key('refresh-services'),
            tooltip: s['refresh'],
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _body(s),
    );
  }

  Widget _body(Strings s) {
    final offers = _list;
    if (_failed && offers == null) {
      return ZErrorState(
        key: const Key('services-error'),
        title: s['svcLoadFailed'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    if (offers == null) return const Center(child: CircularProgressIndicator());

    return RefreshIndicator(
      onRefresh: _load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              ZSpace.md,
              ZSpace.md,
              ZSpace.md,
              ZSpace.sm,
            ),
            sliver: SliverToBoxAdapter(
              child: Text(
                s['svcTitle'],
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
          ),
          if (_failed)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
                child: Text(
                  s['svcLoadFailed'],
                  style: TextStyle(color: ZangarColors.of(context).danger),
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
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
              sliver: SliverList.separated(
                itemCount: offers.length,
                separatorBuilder: (_, _) => const SizedBox(height: ZSpace.sm),
                itemBuilder: (_, i) => _offerCard(s, offers[i]),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              ZSpace.md,
              ZSpace.lg,
              ZSpace.md,
              ZSpace.lg,
            ),
            sliver: SliverToBoxAdapter(
              child: FilledButton(
                key: const Key('add-service'),
                onPressed: _busy ? null : () => _edit(),
                child: Text(s['svcAdd']),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _offerCard(Strings s, OfferService offer) {
    final text = Theme.of(context).textTheme;
    final colors = ZangarColors.of(context);
    return ZCard(
      key: Key('service-${offer.id}'),
      onTap: _busy ? null : () => _edit(offer),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: ZSpace.sm,
            runSpacing: ZSpace.xs,
            children: [
              Text(offer.title, style: text.titleMedium),
              ZStatusBadge(
                kind: offer.active
                    ? ZStatusKind.confirmed
                    : ZStatusKind.neutral,
                label: offer.active ? s['svcActive'] : s['svcInactive'],
              ),
            ],
          ),
          if (offer.imageUrl != null) ...[
            const SizedBox(height: ZSpace.sm),
            ClipRRect(
              borderRadius: BorderRadius.circular(ZSpace.radius),
              child: Image.network(
                offer.imageUrl!,
                key: Key('service-cover-${offer.id}'),
                height: 140,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ],
          const SizedBox(height: ZSpace.sm),
          Text(offer.summary, style: text.bodyMedium),
          const SizedBox(height: ZSpace.xs),
          Text(
            '${offer.masterName} · ${offer.workStart}–${offer.workEnd}',
            style: text.bodySmall?.copyWith(color: colors.muted),
          ),
          const SizedBox(height: ZSpace.sm),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: ZSpace.xs,
            children: [
              Text(
                '${s['svcFrom']} ${formatPrice(offer.priceFrom)}',
                style: text.titleSmall,
              ),
              TextButton(
                key: Key('service-visibility-${offer.id}'),
                style: offer.active
                    ? TextButton.styleFrom(foregroundColor: colors.danger)
                    : null,
                onPressed: _busy ? null : () => _changeVisibility(offer),
                child: _changingOffer == offer.id
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        offer.active ? s['svcDeactivate'] : s['svcActivate'],
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Confirmation shown right after the server creates a service, instead of
/// silently returning to the list. The card is the server row, not local input.
class ServicePublishedScreen extends StatefulWidget {
  const ServicePublishedScreen({super.key, required this.api, required this.offer});
  final ServicesApi api;
  final OfferService offer;

  @override
  State<ServicePublishedScreen> createState() => _ServicePublishedScreenState();
}

class _ServicePublishedScreenState extends State<ServicePublishedScreen> {
  bool _busy = false;

  Future<void> _edit() async {
    if (_busy) return;
    setState(() => _busy = true);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ServiceFormScreen(api: widget.api, existing: widget.offer)),
    );
    // The caller reloads from the server when this screen pops.
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final offer = widget.offer;
    return Scaffold(
      appBar: AppBar(title: Text(s['svcPublishedTitle'])),
      body: ListView(
        key: const Key('svc-published'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          const SizedBox(height: ZSpace.md),
          Center(
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: colors.success.bg, shape: BoxShape.circle),
              child: Icon(Icons.check, size: 38, color: colors.success.fg),
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Text(s['svcPublishedTitle'], key: const Key('svc-published-title'), textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
          const SizedBox(height: ZSpace.sm),
          Text(s['svcPublishedBody'], textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)),
          const SizedBox(height: ZSpace.lg),
          ZCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: ZSpace.sm,
                  runSpacing: ZSpace.xs,
                  children: [
                    Text(offer.title, key: const Key('svc-published-offer'), style: theme.textTheme.titleMedium),
                    ZStatusBadge(
                      kind: offer.active ? ZStatusKind.success : ZStatusKind.neutral,
                      label: offer.active ? s['svcActive'] : s['svcInactive'],
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.sm),
                Text(offer.summary, style: theme.textTheme.bodyMedium),
                const SizedBox(height: ZSpace.xs),
                Text(
                  '${offer.masterName} · ${offer.workStart}–${offer.workEnd}',
                  style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
                ),
                const SizedBox(height: ZSpace.sm),
                Text('${s['svcFrom']} ${formatPrice(offer.priceFrom)}', style: theme.textTheme.titleSmall),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.lg),
          FilledButton(
            key: const Key('svc-published-done'),
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(s['svcPublishedDone']),
          ),
          const SizedBox(height: ZSpace.sm),
          OutlinedButton.icon(
            key: const Key('svc-published-edit'),
            onPressed: _busy ? null : _edit,
            icon: const Icon(Icons.edit_outlined),
            label: Text(s['svcEdit']),
          ),
        ],
      ),
    );
  }
}

final _hhmm = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

class ServiceFormScreen extends StatefulWidget {
  const ServiceFormScreen({super.key, required this.api, this.existing, this.initialCategory, this.photoPicker, this.photoUploader});
  final ServicesApi api;
  final OfferService? existing;
  final ServicePhotoPicker? photoPicker;
  final ServicePhotoUploader? photoUploader;

  /// Preselected category when the form is opened from a category list.
  final String? initialCategory;

  @override
  State<ServiceFormScreen> createState() => _ServiceFormScreenState();
}

class _ServiceFormScreenState extends State<ServiceFormScreen> {
  static const slotChoices = [15, 30, 45, 60, 90, 120, 180];
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _summary = TextEditingController(text: widget.existing?.summary);
  late final _price = TextEditingController(text: widget.existing?.priceFrom.toString());
  late final _master = TextEditingController(text: widget.existing?.masterName);
  late final _included = TextEditingController(text: widget.existing?.included.join('\n'));
  late final _start = TextEditingController(text: widget.existing?.workStart ?? '09:00');
  late final _end = TextEditingController(text: widget.existing?.workEnd ?? '20:00');
  late int _slot = widget.existing?.slotMinutes ?? 60;
  late bool _active = widget.existing?.active ?? true;
  late String? _category = widget.existing?.categoryId ?? widget.initialCategory;
  List<ServiceCategory> _categories = const [];
  bool _sending = false;
  String? _error;
  Set<String> _invalid = {};

  ServiceStats? _stats;
  bool _statsFailed = false;

  @override
  void initState() {
    super.initState();
    widget.api.categories().then((c) {
      if (mounted) setState(() => _categories = c);
    }).catchError((_) {
      // the category is optional: the form stays usable without the list
    });
    if (widget.existing != null) _loadStats();
  }

  Future<void> _loadStats() async {
    try {
      final stats = await widget.api.serviceStats(widget.existing!.id);
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _statsFailed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _statsFailed = true);
    }
  }

  @override
  void dispose() {
    for (final c in [_title, _summary, _price, _master, _included, _start, _end]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Server order counters of this service. Views/conversion are not tracked server-side,
  /// so only real booking counters are shown; a load failure never blocks saving the form.
  Widget _serviceStatsCard(Strings s) {
    final theme = Theme.of(context);
    if (_statsFailed) {
      return ZCard(
        key: const Key('service-stats'),
        child: Row(
          children: [
            Expanded(
              child: Text(s['serviceStatsFailed'], key: const Key('service-stats-failed'), style: theme.textTheme.bodyMedium?.copyWith(color: ZangarColors.of(context).danger)),
            ),
            TextButton(key: const Key('service-stats-retry'), onPressed: _loadStats, child: Text(s['retry'])),
          ],
        ),
      );
    }
    final stats = _stats;
    if (stats == null) return const ZSkeleton(key: Key('service-stats-loading'), height: 120);
    Widget metric(String label, int value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
          child: Row(
            children: [
              Expanded(child: Text(label)),
              const SizedBox(width: ZSpace.sm),
              Text('$value', style: theme.textTheme.titleMedium),
            ],
          ),
        );
    return ZCard(
      key: const Key('service-stats'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['serviceStatsTitle'], style: theme.textTheme.titleMedium),
          const SizedBox(height: ZSpace.sm),
          metric(s['svcStatsTotal'], stats.ordersTotal),
          metric(s['activeOrders'], stats.activeOrders),
          metric(s['completedOrders'], stats.completedOrders),
          metric(s['orderTabCancelled'], stats.cancelledOrders),
          metric(s['sDeclined'], stats.declinedOrders),
        ],
      ),
    );
  }

  OfferInput? _validated() {
    final bad = <String>{};
    final price = int.tryParse(_price.text.trim());
    if (_title.text.trim().isEmpty) bad.add('title');
    if (_summary.text.trim().isEmpty) bad.add('summary');
    if (_master.text.trim().isEmpty) bad.add('master');
    if (price == null || price < 0 || price > 100000000) bad.add('price');
    if (!_hhmm.hasMatch(_start.text.trim())) bad.add('start');
    if (!_hhmm.hasMatch(_end.text.trim())) bad.add('end');
    final lines = [for (final l in _included.text.split('\n')) if (l.trim().isNotEmpty) l.trim()];
    if (lines.length > 12 || lines.any((l) => l.length > 120)) bad.add('included');
    setState(() => _invalid = bad);
    if (bad.isNotEmpty) return null;
    return OfferInput(title: _title.text, summary: _summary.text, priceFrom: price!, masterName: _master.text, included: lines, workStart: _start.text.trim(), workEnd: _end.text.trim(), slotMinutes: _slot, categoryId: _category);
  }

  Future<void> _save() async {
    if (_sending) return;
    final s = Strings.of(context);
    final nav = Navigator.of(context);
    final input = _validated();
    if (input == null) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final e = widget.existing;
      OfferService? created;
      if (e == null) {
        created = await widget.api.create(input);
      } else {
        await widget.api.update(e.id, input);
      }
      // A freshly created service is handed back so the caller can confirm publication.
      if (mounted) nav.pop(created);
    } on ServicesApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e.scheduleLocked
            ? s['svcScheduleLocked']
            : e.invalidHours
                ? s['svcInvalidHours']
                : e.notFound
                    ? s['svcGone']
                    : s['svcSaveFailed'];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = s['svcSaveFailed'];
      });
    }
  }

  Future<void> _toggle() async {
    final e = widget.existing;
    if (e == null || _sending) return;
    final s = Strings.of(context);
    // Hiding an active service is confirmed first; returning it to the catalog is not.
    if (_active && !await confirmDeactivateService(context, e)) return;
    if (!mounted || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final updated = await widget.api.setActive(e.id, active: !_active);
      if (!mounted) return;
      setState(() {
        _sending = false;
        _active = updated.active;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = s['svcSaveFailed'];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    String? err(String k, String key) => _invalid.contains(k) ? s[key] : null;
    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? s['svcAdd'] : s['svcEdit'])),
      body: ListView(padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.lg), children: [
        TextField(key: const Key('svc-title'), controller: _title, maxLength: 120, decoration: InputDecoration(labelText: s['svcName'], errorText: err('title', 'svcRequired'))),
        const SizedBox(height: ZSpace.sm),
        TextField(key: const Key('svc-summary'), controller: _summary, maxLength: 500, maxLines: 3, decoration: InputDecoration(labelText: s['svcSummary'], errorText: err('summary', 'svcRequired'))),
        const SizedBox(height: ZSpace.sm),
        TextField(
          key: const Key('svc-price'),
          controller: _price,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: s['svcPrice'], suffixText: '₸', errorText: err('price', 'svcPriceInvalid')),
        ),
        const SizedBox(height: ZSpace.md),
        TextField(key: const Key('svc-master'), controller: _master, maxLength: 120, decoration: InputDecoration(labelText: s['svcMaster'], errorText: err('master', 'svcRequired'))),
        const SizedBox(height: ZSpace.sm),
        TextField(key: const Key('svc-included'), controller: _included, minLines: 2, maxLines: 6, decoration: InputDecoration(labelText: s['svcIncluded'], helperText: s['svcIncludedHelp'], errorText: err('included', 'svcIncludedInvalid'))),
        const SizedBox(height: ZSpace.md),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: TextField(key: const Key('svc-start'), controller: _start, keyboardType: TextInputType.datetime, decoration: InputDecoration(labelText: s['svcFromTime'], errorText: err('start', 'svcTimeInvalid')))),
          const SizedBox(width: ZSpace.md),
          Expanded(child: TextField(key: const Key('svc-end'), controller: _end, keyboardType: TextInputType.datetime, decoration: InputDecoration(labelText: s['svcToTime'], errorText: err('end', 'svcTimeInvalid')))),
        ]),
        if (_categories.isNotEmpty) ...[
          const SizedBox(height: ZSpace.md),
          DropdownButtonFormField<String?>(
            key: const Key('svc-category'),
            initialValue: _categories.any((c) => c.id == _category) ? _category : null,
            isExpanded: true,
            decoration: InputDecoration(labelText: s['svcCategory']),
            items: [
              DropdownMenuItem<String?>(value: null, child: Text(s['svcNoCategory'])),
              for (final c in _categories) DropdownMenuItem<String?>(value: c.id, child: Text(c.title(s.lang))),
            ],
            onChanged: (v) => setState(() => _category = v),
          ),
        ],
        const SizedBox(height: ZSpace.md),
        DropdownButtonFormField<int>(
          key: const Key('svc-slot'),
          initialValue: _slot,
          isExpanded: true,
          decoration: InputDecoration(labelText: s['svcSlot']),
          items: [for (final m in {...slotChoices, _slot}.toList()..sort()) DropdownMenuItem(value: m, child: Text('$m ${s['svcMinutes']}'))],
          onChanged: (v) => setState(() => _slot = v ?? _slot),
        ),
        const SizedBox(height: ZSpace.lg),
        if (widget.existing != null) ...[
          _serviceStatsCard(s),
          const SizedBox(height: ZSpace.lg),
          ServicePhotosSection(api: widget.api, serviceId: widget.existing!.id, picker: widget.photoPicker, uploader: widget.photoUploader),
        ]
        else ...[
          Text(s['svcPhotosTitle'], style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: ZSpace.xs),
          Text(s['svcPhotosAfterCreate'], style: TextStyle(color: z.muted)),
        ],
        if (_error != null) ...[
          const SizedBox(height: ZSpace.md),
          Text(_error!, key: const Key('svc-error'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: z.danger, fontWeight: FontWeight.w600)),
        ],
        if (widget.existing != null) ...[
          const SizedBox(height: ZSpace.lg),
          Text(_active ? s['svcActiveHelp'] : s['svcInactiveHelp'], style: TextStyle(color: z.muted)),
          const SizedBox(height: ZSpace.sm),
          OutlinedButton(key: const Key('svc-toggle'), onPressed: _sending ? null : _toggle, child: Text(_active ? s['svcDeactivate'] : s['svcActivate'])),
        ],
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(padding: const EdgeInsets.all(ZSpace.md), child: FilledButton(key: const Key('svc-save'), onPressed: _sending ? null : _save, child: Text(s['svcSave']))),
      ),
    );
  }
}
