import 'form_page.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../marketing/banners_api.dart';
import '../disputes/models.dart' show ControlApiException;
import 'access_denied_screen.dart';
import 'strings.dart';

/// Marketing section (slots 083-084): Home banner management on the control
/// banner CRUD — trilingual texts, typed action, city targeting, ordering and
/// visibility. The banner image keeps the existing two-step upload endpoints;
/// attaching an image is a separate step after saving (noted on screen).
/// Campaigns (082), promo codes (085-086) and mailings (087) have no domain
/// entities in the MVP contract and stay blocked in the matrix.
class MarketingScreen extends StatefulWidget {
  const MarketingScreen({super.key, required this.api, this.onGoHome, this.onGoSettings});
  final BannersApi api;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  @override
  State<MarketingScreen> createState() => _MarketingScreenState();
}

class _MarketingScreenState extends State<MarketingScreen> {
  List<ControlBanner>? _items;
  Object? _error;
  bool _loading = true;
  String _query = '';
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.api.banners();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (e is ControlApiException && (e.status == 401 || e.forbidden)) {
          _items = null;
        }
        _error = e;
        _loading = false;
      });
    }
  }

  String _actionLabel(Strings s, String type) => switch (type) {
        'category' => s['mktActionCategory'],
        'service' => s['mktActionService'],
        _ => s['mktActionCatalog'],
      };

  Future<void> _edit(ControlBanner? b) async {
    final saved = await pushFormPage(context, _BannerSheet(api: widget.api, banner: b));
    if (saved == true && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final all = _items;
    final q = _query.trim().toLowerCase();
    final visible = [
      for (final b in all ?? const <ControlBanner>[])

        if (q.isEmpty || '${b.titleRu} ${b.titleKk} ${b.titleEn} ${b.subtitleRu}'.toLowerCase().contains(q)) b,
    ];
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s['tabMarketing'], maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      Text(s['mktSubtitle'], maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodyMedium?.copyWith(color: z.muted)),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('mkt-refresh'),
                  tooltip: s['refresh'],
                  onPressed: _loading ? null : _load,
                  icon: const Icon(Icons.refresh),
                ),
                const SizedBox(width: ZSpace.xs),
                if (MediaQuery.sizeOf(context).width < 700)
                  IconButton.filled(
                    key: const Key('mkt-create'),
                    tooltip: s['mktCreate'],
                    onPressed: () => _edit(null),
                    icon: const Icon(Icons.add),
                  )
                else
                  IntrinsicWidth(
                    child: FilledButton.icon(
                      key: const Key('mkt-create'),
                      onPressed: () => _edit(null),
                      icon: const Icon(Icons.add),
                      label: Text(s['mktCreate']),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _loading && all == null
                ? ListView(
                    padding: const EdgeInsets.all(ZSpace.md),
                    children: [
                      for (var i = 0; i < 3; i++)
                        const Padding(padding: EdgeInsets.only(bottom: ZSpace.md), child: ZSkeleton(height: 72)),
                    ],
                  )
                : (_error != null && all == null)
                ? _errorBody(s)
                : _listBody(s, all ?? const [], visible),
          ),
        ],
      ),
    );
  }

  Widget _errorBody(Strings s) {
    final e = _error;
    if (e is ControlApiException && e.forbidden) {
      return AccessDeniedScreen(key: const Key('forbidden'), onHome: widget.onGoHome, onSettings: widget.onGoSettings);
    }
    return ZErrorState(
      key: const Key('mkt-error'),
      title: s['dirFailed'],
      message: s['dirFailed'],
      retryLabel: s['retry'],
      onRetry: _load,
    );
  }

  Widget _kpi(String key, String label, String value, IconData icon, Color tint) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: ZSpace.md),
      child: SizedBox(
        width: 220,
        child: ZCard(
          key: Key(key),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: tint.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, size: 21, color: tint),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: t.bodySmall?.copyWith(color: z.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(value, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _listBody(Strings s, List<ControlBanner> all, List<ControlBanner> visible) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        key: const Key('mkt-scroll'),
        padding: EdgeInsets.zero,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
            child: Row(
              children: [
                _kpi('kpi-mkt-total', s['mktTotal'], '${all.length}', Icons.campaign_outlined, const Color(0xFF7939E4)),
                _kpi('kpi-mkt-active', s['mktActiveKpi'], '${all.where((b) => b.active).length}', Icons.play_circle_outline, const Color(0xFF2FA46E)),
                _kpi('kpi-mkt-image', s['mktWithImage'], '${all.where((b) => b.hasImage).length}', Icons.image_outlined, const Color(0xFFF59E0B)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.sm),
            child: TextField(
              key: const Key('mkt-search'),
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(hintText: s['mktSearchHint'], prefixIcon: const Icon(Icons.search), isDense: true),
            ),
          ),
          if (visible.isEmpty)
            SizedBox(
              height: 320,
              child: ZEmptyState(key: const Key('mkt-empty'), title: s['mktEmpty']),
            )
          else
            LayoutBuilder(
              builder: (context, bounds) {
                final wide = bounds.maxWidth >= 700 && MediaQuery.textScalerOf(context).scale(16) <= 20;
                return wide ? _table(s, visible) : _cards(s, visible);
              },
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm),
            child: Text('${s['ordersShown']}: ${visible.length}', key: const Key('mkt-shown'), style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }

  Widget _cards(Strings s, List<ControlBanner> items) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView.separated(
      key: const Key('mkt-list'),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
      itemBuilder: (context, i) {
        final b = items[i];
        return ZCard(
          key: Key('banner-${b.id}'),
          onTap: () => _edit(b),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: const Color(0xFF7939E4).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(b.hasImage ? Icons.image_outlined : Icons.campaign_outlined, size: 21, color: const Color(0xFF7939E4)),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(b.title(s.lang), style: t.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text(
                          [
                            _actionLabel(s, b.actionType),
                            b.cities.isEmpty ? s['mktAllCities'] : b.cities,
                          ].join(' · '),
                          style: t.bodySmall?.copyWith(color: z.muted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.xs),
              Align(
                alignment: Alignment.centerRight,
                child: ZStatusBadge(
                  kind: b.active ? ZStatusKind.success : ZStatusKind.neutral,
                  label: b.active ? s['mktActiveSt'] : s['mktInactiveSt'],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _table(Strings s, List<ControlBanner> items) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    Widget head(String text, int flex) => Expanded(
          flex: flex,
          child: Text(text, style: theme.textTheme.bodySmall?.copyWith(color: colors.muted, fontWeight: FontWeight.w600)),
        );
    Widget cell(String text, int flex, {FontWeight? weight}) => Expanded(
          flex: flex,
          child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: weight)),
        );
    return ListView(
      key: const Key('mkt-table'),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: ZSpace.sm),
          child: Row(
            children: [
              head(s['mktThBanner'], 34),
              head(s['mktThAction'], 14),
              head(s['mktThCities'], 18),
              head(s['mktThOrder'], 10),
              head(s['catThStatus'], 16),
            ],
          ),
        ),
        const Divider(height: 1),
        for (final b in items)
          InkWell(
            key: Key('banner-${b.id}'),
            onTap: () => _edit(b),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    flex: 34,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(b.title(s.lang), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium),
                        if (b.subtitle(s.lang).isNotEmpty || b.hasImage)
                          Text(
                            [if (b.subtitle(s.lang).isNotEmpty) b.subtitle(s.lang), if (b.hasImage) s['mktHasImage']].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
                          ),
                      ],
                    ),
                  ),
                  cell(_actionLabel(s, b.actionType), 14),
                  cell(b.cities.isEmpty ? s['mktAllCities'] : b.cities, 18),
                  cell('${b.sortOrder}', 10),
                  Expanded(
                    flex: 16,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ZStatusBadge(
                        kind: b.active ? ZStatusKind.success : ZStatusKind.neutral,
                        label: b.active ? s['mktActiveSt'] : s['mktInactiveSt'],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const Divider(height: 1),
      ],
    );
  }
}

extension ControlBannerTexts on ControlBanner {
  String subtitle(String lang) => switch (lang) {
        'kk' => subtitleKk,
        'en' => subtitleEn,
        _ => subtitleRu,
      };
}

class _BannerSheet extends StatefulWidget {
  const _BannerSheet({required this.api, this.banner});
  final BannersApi api;
  final ControlBanner? banner;

  @override
  State<_BannerSheet> createState() => _BannerSheetState();
}

class _BannerSheetState extends State<_BannerSheet> {
  late final _titleRu = TextEditingController(text: widget.banner?.titleRu);
  late final _titleKk = TextEditingController(text: widget.banner?.titleKk);
  late final _titleEn = TextEditingController(text: widget.banner?.titleEn);
  late final _subRu = TextEditingController(text: widget.banner?.subtitleRu);
  late final _subKk = TextEditingController(text: widget.banner?.subtitleKk);
  late final _subEn = TextEditingController(text: widget.banner?.subtitleEn);
  late final _ctaRu = TextEditingController(text: widget.banner?.ctaRu);
  late final _ctaKk = TextEditingController(text: widget.banner?.ctaKk);
  late final _ctaEn = TextEditingController(text: widget.banner?.ctaEn);
  late String _actionType = widget.banner?.actionType ?? 'catalog';
  late final _target = TextEditingController(text: widget.banner?.actionTarget);
  late final _sort = TextEditingController(text: '${widget.banner?.sortOrder ?? 100}');
  late final _cities = TextEditingController(text: widget.banner?.cities);
  late bool _active = widget.banner?.active ?? true;
  bool _busy = false;
  bool _error = false;

  @override
  void dispose() {
    for (final c in [_titleRu, _titleKk, _titleEn, _subRu, _subKk, _subEn, _ctaRu, _ctaKk, _ctaEn, _target, _sort, _cities]) {
      c.dispose();
    }
    super.dispose();
  }

  int? get _order {
    final value = int.tryParse(_sort.text.trim(), radix: 10);
    return value != null && value >= -2147483648 && value <= 2147483647 ? value : null;
  }

  bool get _validCities => _cities.text.trim().isEmpty ||
      _cities.text.split(',').every((v) => RegExp(r'^[a-z][a-z-]{1,39}$').hasMatch(v.trim()));

  bool get _validTarget => _actionType == 'catalog' ||
      RegExp(r'^[a-fA-F0-9]{8}-(?:[a-fA-F0-9]{4}-){3}[a-fA-F0-9]{12}$').hasMatch(_target.text.trim());

  bool get _valid =>
      _order != null && _validCities && _validTarget &&
      [_titleRu, _titleKk, _titleEn].every((c) => c.text.length <= 120) &&
      [_ctaRu, _ctaKk, _ctaEn].every((c) => c.text.length <= 40) &&
      [_subRu, _subKk, _subEn].every((c) => c.text.length <= 240) &&
      _titleRu.text.trim().isNotEmpty &&
      _titleKk.text.trim().isNotEmpty &&
      _titleEn.text.trim().isNotEmpty &&
      _ctaRu.text.trim().isNotEmpty &&
      _ctaKk.text.trim().isNotEmpty &&
      _ctaEn.text.trim().isNotEmpty;

  static String? _mimeFor(XFile f) {
    final declared = f.mimeType;
    if (declared != null && ['image/jpeg', 'image/png', 'image/webp'].contains(declared)) return declared;
    final name = f.name.toLowerCase();
    if (name.endsWith('.png')) return 'image/png';
    if (name.endsWith('.webp')) return 'image/webp';
    if (name.endsWith('.jpg') || name.endsWith('.jpeg')) return 'image/jpeg';
    return null;
  }

  Future<void> _uploadImage() async {
    final banner = widget.banner;
    if (banner == null || _busy) return;
    final s = Strings.of(context);
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;
    final contentType = _mimeFor(picked);
    final bytes = await picked.readAsBytes();
    if (contentType == null || bytes.isEmpty || bytes.length > 2097152) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['dirActionFailed'])));
      return;
    }
    setState(() => _busy = true);
    try {
      final ticket = await widget.api.requestBannerImage(banner.id, contentType: contentType, sizeBytes: bytes.length);
      await widget.api.putBannerImageBytes(ticket.uploadUrl, bytes, contentType);
      await widget.api.confirmBannerImage(banner.id, contentType: contentType, sizeBytes: bytes.length, revision: ticket.revision);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['mktImageDone'])));
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['dirActionFailed'])));
      }
    }
  }

  Future<void> _save() async {
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _error = false;
    });
    try {
      await widget.api.saveBanner(ControlBanner(
        id: widget.banner?.id ?? '',
        titleRu: _titleRu.text,
        titleKk: _titleKk.text,
        titleEn: _titleEn.text,
        subtitleRu: _subRu.text,
        subtitleKk: _subKk.text,
        subtitleEn: _subEn.text,
        ctaRu: _ctaRu.text,
        ctaKk: _ctaKk.text,
        ctaEn: _ctaEn.text,
        actionType: _actionType,
        actionTarget: _actionType == 'catalog' ? null : _target.text.trim(),
        hasImage: widget.banner?.hasImage ?? false,
        sortOrder: _order!,
        active: _active,
        cities: _cities.text.trim(),
      ));
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['dirActionFailed'])));
      }
    }
  }

  /// ru / kk / en variants of one field side by side when there is room.
  Widget _trio(String caption, Widget a, Widget b, Widget c) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(padding: const EdgeInsets.only(bottom: ZSpace.xs), child: Text(caption, style: Theme.of(context).textTheme.labelLarge)),
          LayoutBuilder(
        builder: (context, box) => box.maxWidth >= 640
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: a),
                const SizedBox(width: ZSpace.sm),
                Expanded(child: b),
                const SizedBox(width: ZSpace.sm),
                Expanded(child: c),
              ])
            : Column(children: [a, b, c]),
          ),
        ],
      );

  Widget _field(String key, TextEditingController c, String label) {
    final s = Strings.of(context);
    final error = c == _sort && _order == null ? s['wholeNumber']
        : c == _cities && !_validCities ? s['cityCodes']
        : c == _target && !_validTarget ? s['mktActionTarget'] : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: TextField(
        key: Key(key),
        controller: c,
        maxLength: key.startsWith('mkt-f-cta-') ? 40 : key.startsWith('mkt-f-title-') ? 120 : c == _cities ? null : 240,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(labelText: label, isDense: true, errorText: error, errorMaxLines: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, MediaQuery.viewInsetsOf(context).bottom + ZSpace.md),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.banner == null ? s['mktCreate'] : s['mktEdit'], style: t.titleLarge),
            const SizedBox(height: ZSpace.sm),
            _trio(
              s['bannerTitle'],
              _field('mkt-f-title-ru', _titleRu, 'RU'),
              _field('mkt-f-title-kk', _titleKk, 'KK'),
              _field('mkt-f-title-en', _titleEn, 'EN'),
            ),
            _trio(
              s['mktSubtitleF'],
              _field('mkt-f-sub-ru', _subRu, 'RU'),
              _field('mkt-f-sub-kk', _subKk, 'KK'),
              _field('mkt-f-sub-en', _subEn, 'EN'),
            ),
            _trio(
              s['mktCta'],
              _field('mkt-f-cta-ru', _ctaRu, 'RU'),
              _field('mkt-f-cta-kk', _ctaKk, 'KK'),
              _field('mkt-f-cta-en', _ctaEn, 'EN'),
            ),
            Text(s['mktActionType'], style: t.bodyMedium),
            const SizedBox(height: ZSpace.xs),
            Wrap(
              spacing: ZSpace.xs,
              children: [
                for (final type in ['catalog', 'category', 'service'])
                  ChoiceChip(
                    key: Key('mkt-action-$type'),
                    label: Text(s[switch (type) {
                      'category' => 'mktActionCategory',
                      'service' => 'mktActionService',
                      _ => 'mktActionCatalog',
                    }]),
                    selected: _actionType == type,
                    onSelected: (_) => setState(() => _actionType = type),
                  ),
              ],
            ),
            const SizedBox(height: ZSpace.sm),
            if (_actionType != 'catalog') _field('mkt-f-target', _target, s['mktActionTarget']),
            _field('mkt-f-sort', _sort, s['mktSort']),
            _field('mkt-f-cities', _cities, s['mktCitiesF']),
            SwitchListTile(
              key: const Key('mkt-f-active'),
              contentPadding: EdgeInsets.zero,
              title: Text(s['mktActiveSt']),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
            Text(s['mktImageNote'], style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
            if (widget.banner != null) ...[
              const SizedBox(height: ZSpace.sm),
              OutlinedButton.icon(
                key: const Key('mkt-image-btn'),
                onPressed: _busy ? null : _uploadImage,
                icon: const Icon(Icons.image_outlined),
                label: Text(s['mktUploadImage']),
              ),
            ],
            if (_error) Text(s['dirActionFailed'], key: const Key('mkt-f-error'), style: TextStyle(color: ZangarColors.of(context).danger)),
            const SizedBox(height: ZSpace.sm),
            FilledButton(key: const Key('mkt-save'), onPressed: _valid && !_busy ? _save : null, child: Text(s['save'])),
          ],
        ),
      ),
    );
  }
}
