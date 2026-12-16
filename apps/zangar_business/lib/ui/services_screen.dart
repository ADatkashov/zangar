import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'biz_chrome.dart';
import 'service_categories_screen.dart';
import 'service_details_screen.dart';
import 'service_photos.dart';
import 'service_wizard.dart';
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
Future<void> showServicePublished(
  BuildContext context,
  ServicesApi api,
  OfferService offer,
) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ServicePublishedScreen(api: api, offer: offer),
    ),
  );
}

/// Confirmation sheet for hiding an active service. The action stays reversible:
/// the service can be returned to the catalog afterwards.
Future<bool> confirmDeactivateService(
  BuildContext context,
  OfferService offer,
) async {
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
                decoration: BoxDecoration(
                  // Ref 44: peach tile with an orange pause emblem.
                  color: const Color(0xFFF97316).withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(ZSpace.radius * 2),
                ),
                child: const Icon(
                  Icons.pause_circle_outline,
                  size: 34,
                  color: Color(0xFFF97316),
                ),
              ),
            ),
            const SizedBox(height: ZSpace.md),
            Text(
              s['svcDeactivateTitle'],
              key: const Key('svc-deactivate-title'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: ZSpace.xs),
            Text(
              offer.title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall?.copyWith(color: colors.muted),
            ),
            const SizedBox(height: ZSpace.sm),
            Text(
              s['svcDeactivateBody'],
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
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
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s['svcSaveFailed'])),
      );
    } finally {
      if (mounted) setState(() => _changingOffer = null);
    }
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
    final active = offers.where((o) => o.active).length;
    final entries = [
      (_SvcFilter.all, s['svcFilterAll'], offers.length),
      (_SvcFilter.active, s['svcFilterActive'], active),
      (_SvcFilter.inactive, s['svcFilterInactive'], offers.length - active),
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
        if ((_filter == _SvcFilter.all ||
                (_filter == _SvcFilter.active) == o.active) &&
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
                        s['svcNoMatch'],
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
                      itemBuilder: (_, i) => _offerCard(s, shown[i]),
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: ZSpace.md)),
              ],
            ),
          ),
        ),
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

  Widget _offerCard(Strings s, OfferService offer) {
    final text = Theme.of(context).textTheme;
    final colors = ZangarColors.of(context);
    final busyHere = _changingOffer == offer.id;
    return Material(
      key: Key('service-${offer.id}'),
      color: colors.card,
      borderRadius: BorderRadius.circular(18),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: _busy ? null : () => _openDetails(offer),
        child: Ink(
          decoration: BoxDecoration(
            color: ZangarColors.of(context).card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.outline.withValues(alpha: .6)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x142A0C8C),
                blurRadius: 12,
                offset: Offset(0, 3),
              ),
            ],
          ),
          padding: const EdgeInsets.all(ZSpace.sm + 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _thumb(offer, colors),
              const SizedBox(width: ZSpace.sm + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      offer.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      offer.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(color: colors.muted),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${s['svcFrom']} ${formatPrice(offer.priceFrom)}',
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${offer.masterName} · ${offer.workStart}–${offer.workEnd}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(color: colors.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: ZSpace.xs),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _statusPill(s, offer, colors),
                  if (busyHere)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else
                    PopupMenuButton<String>(
                      key: Key('service-menu-${offer.id}'),
                      tooltip: s['svcMenu'],
                      enabled: !_busy,
                      icon: Icon(Icons.more_horiz, color: colors.muted),
                      onSelected: (v) =>
                          v == 'edit' ? _edit(offer) : _changeVisibility(offer),
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          key: Key('service-edit-${offer.id}'),
                          value: 'edit',
                          child: Text(s['svcEdit']),
                        ),
                        PopupMenuItem(
                          key: Key('service-visibility-${offer.id}'),
                          value: 'visibility',
                          child: Text(
                            offer.active
                                ? s['svcDeactivate']
                                : s['svcActivate'],
                            style: offer.active
                                ? TextStyle(color: colors.danger)
                                : null,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusPill(Strings s, OfferService offer, ZangarColors colors) {
    final fg = offer.active ? const Color(0xFF1B8A4B) : colors.muted;
    final bg = offer.active ? const Color(0xFFE3F5EA) : colors.skeleton;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Text(
            offer.active ? s['svcStatusActive'] : s['svcStatusInactive'],
            style: TextStyle(
              color: fg,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _thumb(OfferService offer, ZangarColors colors) {
    const size = 72.0;
    final radius = BorderRadius.circular(14);
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: radius,
      ),
      child: Icon(
        Icons.home_repair_service_outlined,
        color: colors.primary,
        size: 32,
      ),
    );
    if (offer.imageUrl == null) return fallback;
    return ClipRRect(
      borderRadius: radius,
      child: Image.network(
        offer.imageUrl!,
        key: Key('service-cover-${offer.id}'),
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

enum _SvcFilter { all, active, inactive }

/// Confirmation shown right after the server creates a service, instead of
/// silently returning to the list. The card is the server row, not local input.
class ServicePublishedScreen extends StatefulWidget {
  const ServicePublishedScreen({
    super.key,
    required this.api,
    required this.offer,
  });
  final ServicesApi api;
  final OfferService offer;

  @override
  State<ServicePublishedScreen> createState() => _ServicePublishedScreenState();
}

class _ServicePublishedScreenState extends State<ServicePublishedScreen> {
  bool _busy = false;
  ServiceCategory? _category;

  @override
  void initState() {
    super.initState();
    _loadCategory();
  }

  Future<void> _loadCategory() async {
    try {
      for (final c in await widget.api.categories()) {
        if (c.id == widget.offer.categoryId && mounted) setState(() => _category = c);
      }
    } catch (_) {
      // category line stays hidden
    }
  }

  Future<void> _view() async {
    if (_busy) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ServiceDetailsScreen(api: widget.api, offer: widget.offer),
      ),
    );
  }

  Future<void> _addAnother() async {
    if (_busy) return;
    setState(() => _busy = true);
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ServiceFormScreen(api: widget.api),
      ),
    );
  }

  Widget _thumb(double size) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final url = widget.offer.imageUrl;
    Widget fallback() => Container(
          width: size,
          height: size,
          color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
          child: const Icon(Icons.handyman_outlined, color: Color(0xFF7025EF), size: 32),
        );
    if (url == null || url.isEmpty) return fallback();
    return Image.network(url, width: size, height: size, fit: BoxFit.cover, errorBuilder: (context, error, stack) => fallback());
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final offer = widget.offer;
    final category = _category?.title(s.lang);
    final buttonStyle = FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)));
    final outlineStyle = OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.md),
      foregroundColor: const Color(0xFF7025EF),
      side: const BorderSide(color: Color(0xFF7025EF)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );
    return Scaffold(
      appBar: BizAppBar(title: Text(s['svcPublishedTitle'])),
      body: ListView(
        key: const Key('svc-published'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          const SizedBox(height: ZSpace.md),
          Center(child: CustomPaint(key: const Key('svc-published-badge'), size: const Size(190, 150), painter: _PublishedBadgePainter())),
          const SizedBox(height: ZSpace.md),
          Text(
            s['svcPublishedSuccessTitle'],
            key: const Key('svc-published-title'),
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: ZSpace.sm),
          Text(
            s['svcPublishedNamed'].replaceAll('{title}', offer.title),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(color: colors.muted, fontSize: 17),
          ),
          const SizedBox(height: ZSpace.lg),
          ZCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(borderRadius: BorderRadius.circular(14), child: _thumb(76)),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              offer.title,
                              key: const Key('svc-published-offer'),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: ZSpace.sm),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: offer.active ? const Color(0xFFD9FBE7) : colors.skeleton, borderRadius: BorderRadius.circular(999)),
                            child: Text(offer.active ? s['svcActiveShort'] : s['svcInactive'], style: theme.textTheme.bodySmall?.copyWith(color: offer.active ? const Color(0xFF067647) : colors.muted, fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ),
                      if (category != null) ...[
                        const SizedBox(height: ZSpace.xs),
                        Row(children: [
                          const Icon(Icons.layers_outlined, color: Color(0xFF7025EF), size: 18),
                          const SizedBox(width: 4),
                          Flexible(child: Text(category, style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted))),
                        ]),
                      ],
                      const SizedBox(height: ZSpace.xs),
                      Row(children: [
                        const Icon(Icons.schedule_outlined, color: Color(0xFF7025EF), size: 18),
                        const SizedBox(width: 4),
                        Flexible(child: Text(formatServiceDuration(s, offer.slotMinutes), style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted))),
                      ]),
                      const SizedBox(height: ZSpace.xs),
                      Text(formatPrice(offer.priceFrom), key: const Key('svc-published-price'), style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.lg),
          FilledButton.icon(
            key: const Key('svc-published-view'),
            onPressed: _busy ? null : _view,
            style: buttonStyle,
            icon: const Icon(Icons.visibility_outlined),
            label: Text(s['svcViewService']),
          ),
          const SizedBox(height: ZSpace.sm),
          OutlinedButton.icon(
            key: const Key('svc-published-add'),
            onPressed: _busy ? null : _addAnother,
            style: outlineStyle,
            icon: const Icon(Icons.add),
            label: Text(s['svcAddAnother']),
          ),
          const SizedBox(height: ZSpace.sm),
          OutlinedButton(
            key: const Key('svc-published-done'),
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            style: outlineStyle,
            child: Text(s['svcBackToServices']),
          ),
        ],
      ),
    );
  }
}

/// Ref 39 success illustration: rotated white rounded square with a thick
/// violet border and a green check, surrounded by short colored rays.
class _PublishedBadgePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final rayColors = [const Color(0xFF7025EF), const Color(0xFFFFC400), const Color(0xFF22C55E), const Color(0xFFF43F5E)];
    final rayPaint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 7;
    const angles = [-2.6, -2.2, -1.7, -1.2, -0.7, -0.2, 0.5, 2.8];
    for (var i = 0; i < angles.length; i++) {
      final a = angles[i];
      rayPaint.color = rayColors[i % rayColors.length];
      canvas.drawLine(
        center + Offset.fromDirection(a, 72),
        center + Offset.fromDirection(a, 90),
        rayPaint,
      );
    }
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-0.1);
    final rect = Rect.fromCenter(center: Offset.zero, width: 128, height: 128);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(34));
    final fill = Paint()..color = Colors.white;
    canvas.drawRRect(rrect, fill);
    final border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 15
      ..color = const Color(0xFF7025EF);
    canvas.drawRRect(rrect.deflate(7), border);
    final check = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 13
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF22C55E);
    final path = Path()
      ..moveTo(-28, 2)
      ..lineTo(-8, 22)
      ..lineTo(30, -24);
    canvas.drawPath(path, check);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

final _hhmm = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

/// New services run through the five-step wizard (refs 34-38); an existing service opens the edit form.
class ServiceFormScreen extends StatelessWidget {
  const ServiceFormScreen({
    super.key,
    required this.api,
    this.existing,
    this.initialCategory,
    this.photoPicker,
    this.photoUploader,
  });
  final ServicesApi api;
  final OfferService? existing;
  final String? initialCategory;
  final ServicePhotoPicker? photoPicker;
  final ServicePhotoUploader? photoUploader;

  @override
  Widget build(BuildContext context) => existing == null
      ? ServiceWizardScreen(
          api: api,
          initialCategory: initialCategory,
          photoPicker: photoPicker,
          photoUploader: photoUploader,
        )
      : ServiceEditScreen(
          api: api,
          existing: existing,
          initialCategory: initialCategory,
          photoPicker: photoPicker,
          photoUploader: photoUploader,
        );
}

class ServiceEditScreen extends StatefulWidget {
  const ServiceEditScreen({
    super.key,
    required this.api,
    this.existing,
    this.initialCategory,
    this.photoPicker,
    this.photoUploader,
  });
  final ServicesApi api;
  final OfferService? existing;
  final ServicePhotoPicker? photoPicker;
  final ServicePhotoUploader? photoUploader;

  /// Preselected category when the form is opened from a category list.
  final String? initialCategory;

  @override
  State<ServiceEditScreen> createState() => _ServiceEditScreenState();
}

class _ServiceEditScreenState extends State<ServiceEditScreen> {
  static const slotChoices = [15, 30, 45, 60, 90, 120, 180];
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _summary = TextEditingController(text: widget.existing?.summary);
  late final _price = TextEditingController(
    text: widget.existing?.priceFrom.toString(),
  );
  late final _master = TextEditingController(text: widget.existing?.masterName);
  late final _included = TextEditingController(
    text: widget.existing?.included.join('\n'),
  );
  late final _start = TextEditingController(
    text: widget.existing?.workStart ?? '09:00',
  );
  late final _end = TextEditingController(
    text: widget.existing?.workEnd ?? '20:00',
  );
  late int _slot = widget.existing?.slotMinutes ?? 60;
  late bool _active = widget.existing?.active ?? true;
  late String? _category =
      widget.existing?.categoryId ?? widget.initialCategory;
  List<ServiceCategory> _categories = const [];
  bool _sending = false;
  String? _error;
  Set<String> _invalid = {};

  ServiceStats? _stats;
  bool _statsFailed = false;

  @override
  void initState() {
    super.initState();
    widget.api
        .categories()
        .then((c) {
          if (mounted) setState(() => _categories = c);
        })
        .catchError((_) {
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
    for (final c in [
      _title,
      _summary,
      _price,
      _master,
      _included,
      _start,
      _end,
    ]) {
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
              child: Text(
                s['serviceStatsFailed'],
                key: const Key('service-stats-failed'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: ZangarColors.of(context).danger,
                ),
              ),
            ),
            TextButton(
              key: const Key('service-stats-retry'),
              onPressed: _loadStats,
              child: Text(s['retry']),
            ),
          ],
        ),
      );
    }
    final stats = _stats;
    if (stats == null) {
      return const ZSkeleton(key: Key('service-stats-loading'), height: 120);
    }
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
    final lines = [
      for (final l in _included.text.split('\n'))
        if (l.trim().isNotEmpty) l.trim(),
    ];
    final tooMany = lines.length > 12 || lines.any((l) => l.length > 120);
    if (tooMany) bad.add('included');
    setState(() => _invalid = bad);
    if (bad.isNotEmpty) return null;
    return OfferInput(
      title: _title.text,
      summary: _summary.text,
      priceFrom: price!,
      masterName: _master.text,
      included: lines,
      workStart: _start.text.trim(),
      workEnd: _end.text.trim(),
      slotMinutes: _slot,
      categoryId: _category,
    );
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
      appBar: BizAppBar(
        title: Text(widget.existing == null ? s['svcAdd'] : s['svcEditingTitle']),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          ZSpace.md,
          ZSpace.sm,
          ZSpace.md,
          ZSpace.lg,
        ),
        children: [
          // Ref 42: photos first, then the editable fields.
          if (widget.existing != null) ...[
            ServicePhotosSection(
              api: widget.api,
              serviceId: widget.existing!.id,
              picker: widget.photoPicker,
              uploader: widget.photoUploader,
            ),
            const SizedBox(height: ZSpace.lg),
          ] else ...[
            Text(
              s['svcPhotosTitle'],
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: ZSpace.xs),
            Text(s['svcPhotosAfterCreate'], style: TextStyle(color: z.muted)),
            const SizedBox(height: ZSpace.md),
          ],
          TextField(
            key: const Key('svc-title'),
            controller: _title,
            maxLength: 120,
            decoration: InputDecoration(
              labelText: s['svcName'],
              errorText: err('title', 'svcRequired'),
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          if (_categories.isNotEmpty) ...[
            DropdownButtonFormField<String?>(
              key: const Key('svc-category'),
              initialValue: _categories.any((c) => c.id == _category)
                  ? _category
                  : null,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: s['svcCategory'],
                prefixIcon: const Icon(Icons.layers_outlined, color: Color(0xFF7025EF)),
              ),
              items: [
                DropdownMenuItem<String?>(
                  value: null,
                  child: Text(s['svcNoCategory']),
                ),
                for (final c in _categories)
                  DropdownMenuItem<String?>(
                    value: c.id,
                    child: Text(c.title(s.lang)),
                  ),
              ],
              onChanged: (v) => setState(() => _category = v),
            ),
            const SizedBox(height: ZSpace.sm),
          ],
          TextField(
            key: const Key('svc-summary'),
            controller: _summary,
            maxLength: 500,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: s['svcSummary'],
              errorText: err('summary', 'svcRequired'),
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          // Ref 42: cost and duration side by side.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  key: const Key('svc-price'),
                  controller: _price,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: s['svcPrice'],
                    suffixText: '₸',
                    errorText: err('price', 'svcPriceInvalid'),
                  ),
                ),
              ),
              const SizedBox(width: ZSpace.md),
              Expanded(
                child: DropdownButtonFormField<int>(
                  key: const Key('svc-slot'),
                  initialValue: _slot,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s['svcSlot']),
                  items: [
                    for (final m in {...slotChoices, _slot}.toList()..sort())
                      DropdownMenuItem(
                        value: m,
                        child: Text(formatServiceDuration(s, m)),
                      ),
                  ],
                  onChanged: (v) => setState(() => _slot = v ?? _slot),
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          TextField(
            key: const Key('svc-master'),
            controller: _master,
            maxLength: 120,
            decoration: InputDecoration(
              labelText: s['svcMaster'],
              errorText: err('master', 'svcRequired'),
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          TextField(
            key: const Key('svc-included'),
            controller: _included,
            minLines: 2,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: s['svcIncluded'],
              helperText: s['svcIncludedHelp'],
              errorText: err('included', 'svcIncludedInvalid'),
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  key: const Key('svc-start'),
                  controller: _start,
                  keyboardType: TextInputType.datetime,
                  decoration: InputDecoration(
                    labelText: s['svcFromTime'],
                    errorText: err('start', 'svcTimeInvalid'),
                  ),
                ),
              ),
              const SizedBox(width: ZSpace.md),
              Expanded(
                child: TextField(
                  key: const Key('svc-end'),
                  controller: _end,
                  keyboardType: TextInputType.datetime,
                  decoration: InputDecoration(
                    labelText: s['svcToTime'],
                    errorText: err('end', 'svcTimeInvalid'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          const SizedBox(height: ZSpace.lg),
          if (widget.existing != null) ...[
            _serviceStatsCard(s),
          ],
          if (_error != null) ...[
            const SizedBox(height: ZSpace.md),
            Text(
              _error!,
              key: const Key('svc-error'),
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: z.danger, fontWeight: FontWeight.w600),
            ),
          ],
          if (widget.existing != null) ...[
            const SizedBox(height: ZSpace.lg),
            Text(
              _active ? s['svcActiveHelp'] : s['svcInactiveHelp'],
              style: TextStyle(color: z.muted),
            ),
            const SizedBox(height: ZSpace.sm),
            OutlinedButton(
              key: const Key('svc-toggle'),
              onPressed: _sending ? null : _toggle,
              child: Text(_active ? s['svcDeactivate'] : s['svcActivate']),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(ZSpace.md),
          child: FilledButton(
            key: const Key('svc-save'),
            onPressed: _sending ? null : _save,
            style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
            child: Text(s['svcSaveChanges']),
          ),
        ),
      ),
    );
  }
}
