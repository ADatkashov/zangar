import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../catalog/catalog_api.dart';
import '../../catalog/service_editor_api.dart';
import '../../partners/partners_api.dart';
import '../admins/admin_parts.dart' show inlineButton;
import '../localization/loc.dart';
import '../wired/failure.dart';
import 'service_attributes.dart';
import 'service_editor_route.dart' show newServiceKey;

/// Create (serviceId == null) or edit form of one service on the Control editor contract.
class ServiceEditorScreen extends StatefulWidget {
  const ServiceEditorScreen({
    super.key,
    required this.api,
    required this.catalog,
    this.partners,
    this.serviceId,
    this.editable = true,
    this.dirty,
  });
  final ServiceEditorApi api;
  final CatalogApi catalog;
  final PartnersApi? partners;
  final String? serviceId;
  final bool editable;
  final ValueNotifier<bool>? dirty;

  @override
  State<ServiceEditorScreen> createState() => _ServiceEditorScreenState();
}

class _ServiceEditorScreenState extends State<ServiceEditorScreen> {
  static const _priceTypes = {
    'from': 'sePtFrom',
    'fixed': 'sePtFixed',
    'negotiable': 'sePtNegotiable',
    'after_diagnostics': 'sePtAfterDiagnostics',
  };

  final _title = TextEditingController();
  final _titleKk = TextEditingController();
  final _titleEn = TextEditingController();
  final _summary = TextEditingController();
  final _summaryKk = TextEditingController();
  final _summaryEn = TextEditingController();
  final _price = TextEditingController();
  final _duration = TextEditingController(text: '60');
  final _warranty = TextEditingController();
  ServiceAttributesModel _attrs = ServiceAttributesModel();
  final _createKey = newServiceKey();

  List<Category> _categories = const [];
  List<CityRow> _cities = const [];
  List<Partner> _partners = const [];
  ServiceDetail? _detail;
  String? _categoryId;
  String? _city;
  String? _partnerId;
  String _priceType = 'from';
  bool _active = true;
  bool _featured = false;
  bool _onlinePayment = false;
  bool _requiresVisit = false;
  bool _loading = true;
  bool _busy = false;
  bool _loadFailed = false;
  Object? _loadError;
  String? _savedId; // set once the service itself is stored; a retry then only repeats the attributes
  String? _error;
  bool _submitted = false;

  bool get _create => widget.serviceId == null;
  bool get _editable => widget.editable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    for (final c in [_title, _titleKk, _titleEn, _summary, _summaryKk, _summaryEn, _price, _duration, _warranty]) {
      c.dispose();
    }
    _attrs.dispose();
    super.dispose();
  }

  void _mark() {
    widget.dirty?.value = true;
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    final lang = Loc.of(context).lang;
    try {
      final categories = await widget.catalog.categories();
      final cities = await widget.catalog.cities(lang);
      final detail = _create ? null : await widget.api.get(widget.serviceId!);
      final partners = _create && widget.partners != null ? await widget.partners!.partners() : const <Partner>[];
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _cities = cities;
        _partners = partners;
        _loading = false;
        if (detail != null) _apply(detail);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
        _loadError = e;
      });
    }
  }

  void _apply(ServiceDetail d) {
    _detail = d;
    _title.text = d.title;
    _titleKk.text = d.titleKk ?? '';
    _titleEn.text = d.titleEn ?? '';
    _summary.text = d.summary;
    _summaryKk.text = d.summaryKk ?? '';
    _summaryEn.text = d.summaryEn ?? '';
    _price.text = '${d.priceFrom}';
    _duration.text = '${d.durationMinutes}';
    _warranty.text = d.warrantyMonths?.toString() ?? '';
    _categoryId = d.categoryId;
    _city = d.city;
    _partnerId = d.partnerId;
    _priceType = _priceTypes.containsKey(d.priceType) ? d.priceType : 'from';
    _active = d.active;
    _featured = d.featured;
    _onlinePayment = d.onlinePayment;
    _requiresVisit = d.requiresVisit;
    _attrs.dispose();
    _attrs = ServiceAttributesModel(d.attributes);
  }

  int? _int(TextEditingController c, int min, int max) {
    final v = int.tryParse(c.text.replaceAll(RegExp(r'\s'), ''));
    return v != null && v >= min && v <= max ? v : null;
  }

  bool get _warrantyOk => _warranty.text.trim().isEmpty || _int(_warranty, 1, 120) != null;

  bool get _valid =>
      _title.text.trim().isNotEmpty &&
      _summary.text.trim().isNotEmpty &&
      _categoryId != null &&
      _city != null &&
      (!_create || _partnerId != null) &&
      _int(_price, 0, 100000000) != null &&
      _int(_duration, 15, 480) != null &&
      _warrantyOk &&
      _attrs.valid;

  String? _opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  ServiceDraft _draft() => ServiceDraft(
    id: _create ? _createKey : null,
    partnerId: _create ? _partnerId : null,
    city: _city!,
    title: _title.text.trim(),
    summary: _summary.text.trim(),
    titleKk: _opt(_titleKk),
    titleEn: _opt(_titleEn),
    summaryKk: _opt(_summaryKk),
    summaryEn: _opt(_summaryEn),
    categoryId: _categoryId!,
    priceFrom: _int(_price, 0, 100000000)!,
    priceType: _priceType,
    durationMinutes: _int(_duration, 15, 480)!,
    active: _active,
    featured: _featured,
    onlinePayment: _onlinePayment,
    requiresVisit: _requiresVisit,
    warrantyMonths: _opt(_warranty) == null ? null : _int(_warranty, 1, 120),
  );

  Future<void> _save() async {
    final l = Loc.of(context);
    setState(() {
      _submitted = true;
      _error = null;
    });
    if (!_valid || _busy) return;
    setState(() => _busy = true);
    try {
      if (_savedId == null) {
        final saved = _create ? await widget.api.create(_draft()) : await widget.api.update(widget.serviceId!, _draft());
        _savedId = saved.id;
      }
      final id = _savedId!;
      if (_create && _attrs.length > 0 || _attrs.changed) {
        try {
          await widget.api.replaceAttributes(id, _attrs.items);
          _attrs.markSaved();
        } catch (e) {
          if (mounted) setState(() => _error = '${l['seAttrsFailed']} ${failureText(l, e)}');
          return;
        }
      }
      widget.dirty?.value = false;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l['seSaved'])));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _card(Widget child, {String? key}) =>
      Padding(padding: const EdgeInsets.only(bottom: ZSpace.md), child: ZCard(key: key == null ? null : Key(key), child: child));

  Widget _title2(String text) => Padding(
    padding: const EdgeInsets.only(bottom: ZSpace.sm),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
  );

  Widget _text(
    String key,
    TextEditingController c,
    String label, {
    int? max,
    int lines = 1,
    String? error,
    bool digits = false,
    bool showCount = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: ZSpace.sm),
    child: TextField(
      key: Key(key),
      controller: c,
      enabled: _editable && !_busy,
      maxLength: max,
      minLines: lines,
      maxLines: lines,
      keyboardType: digits ? TextInputType.number : (lines > 1 ? TextInputType.multiline : TextInputType.text),
      onChanged: (_) => _mark(),
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        errorText: error,
        counterText: showCount ? null : '',
      ),
    ),
  );

  String? _req(TextEditingController c, Loc l) => _submitted && c.text.trim().isEmpty ? l['seRequired'] : null;

  Widget _dropdown<T>(String key, String label, T? value, Map<T, String> items, ValueChanged<T?> onChanged, {String? error}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: ZSpace.sm),
        child: DropdownButtonFormField<T>(
          key: Key(key),
          initialValue: items.containsKey(value) ? value : null,
          isExpanded: true,
          decoration: InputDecoration(labelText: label, isDense: true, errorText: error),
          items: [for (final e in items.entries) DropdownMenuItem<T>(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
          onChanged: _editable && !_busy ? (v) {
            onChanged(v);
            _mark();
          } : null,
        ),
      );

  Widget _switch(String key, String label, bool value, ValueChanged<bool> onChanged) => SwitchListTile(
    key: Key(key),
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    value: value,
    onChanged: _editable && !_busy ? (v) {
      onChanged(v);
      _mark();
    } : null,
  );

  Widget _basic(Loc l) {
    final cats = {for (final c in _categories) c.id: c.title(l.lang)};
    final cities = {for (final c in _cities) c.slug: c.name, ?_city: _cities.where((c) => c.slug == _city).map((c) => c.name).firstOrNull ?? _city!};
    final partners = {for (final p in _partners) p.id: p.tradeName ?? p.name};
    return _card(
      key: 'se-basic',
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title2(l['seBasic']),
          _text('se-title', _title, '${l['seTitleRu']} *', max: 120, error: _req(_title, l)),
          LayoutBuilder(
            builder: (context, box) {
              final category = _dropdown<String>('se-category', '${l['seCategory']} *', _categoryId, cats, (v) => setState(() => _categoryId = v),
                  error: _submitted && _categoryId == null ? l['seRequired'] : null);
              final city = _dropdown<String>('se-city', '${l['seCity']} *', _city, cities, (v) => setState(() => _city = v),
                  error: _submitted && _city == null ? l['seRequired'] : null);
              return box.maxWidth >= 520
                  ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: category), const SizedBox(width: ZSpace.sm), Expanded(child: city)])
                  : Column(children: [category, city]);
            },
          ),
          if (_create)
            _partners.isEmpty
                ? Padding(
                    padding: const EdgeInsets.only(bottom: ZSpace.sm),
                    child: Text(l['seNoPartners'], key: const Key('se-no-partners'), style: TextStyle(color: ZangarColors.of(context).danger)),
                  )
                : _dropdown<String>('se-partner', '${l['sePartner']} *', _partnerId, partners, (v) => setState(() => _partnerId = v),
                    error: _submitted && _partnerId == null ? l['seRequired'] : null)
          else if (_detail != null)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: InputDecorator(
                decoration: InputDecoration(labelText: l['sePartner'], isDense: true, helperText: l['sePartnerFixed'], helperMaxLines: 2),
                child: Text(_detail!.partnerName, key: const Key('se-partner-name')),
              ),
            ),
          _text('se-summary', _summary, '${l['seSummary']} *', max: 500, lines: 4, error: _req(_summary, l), showCount: true),
          ExpansionTile(
            key: const Key('se-translations'),
            tilePadding: EdgeInsets.zero,
            title: Text(l['seTranslations']),
            children: [
              _text('se-title-kk', _titleKk, l['seTitleKk'], max: 120),
              _text('se-title-en', _titleEn, l['seTitleEn'], max: 120),
              _text('se-summary-kk', _summaryKk, l['seSummaryKk'], max: 500, lines: 3, showCount: true),
              _text('se-summary-en', _summaryEn, l['seSummaryEn'], max: 500, lines: 3, showCount: true),
            ],
          ),
          const Divider(height: ZSpace.lg),
          _title2(l['seParams']),
          LayoutBuilder(
            builder: (context, box) {
              final price = _text('se-price', _price, '${l['sePrice']} *', digits: true, error: _submitted && _int(_price, 0, 100000000) == null ? l['sePriceBad'] : null);
              final type = _dropdown<String>('se-price-type', l['sePriceType'], _priceType, {for (final e in _priceTypes.entries) e.key: l[e.value]}, (v) => setState(() => _priceType = v ?? 'from'));
              final duration = _text('se-duration', _duration, '${l['seDuration']} *', digits: true, error: _submitted && _int(_duration, 15, 480) == null ? l['seDurationBad'] : null);
              final warranty = _text('se-warranty', _warranty, l['seWarranty'], digits: true, error: _submitted && !_warrantyOk ? l['seWarrantyBad'] : null);
              return box.maxWidth >= 520
                  ? Column(children: [
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: price), const SizedBox(width: ZSpace.sm), Expanded(child: type)]),
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: duration), const SizedBox(width: ZSpace.sm), Expanded(child: warranty)]),
                    ])
                  : Column(children: [price, type, duration, warranty]);
            },
          ),
        ],
      ),
    );
  }

  Widget _side(Loc l) {
    final t = Theme.of(context).textTheme;
    final muted = t.bodySmall?.copyWith(color: ZangarColors.of(context).muted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _card(
          key: 'se-images',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _title2(l['seImages']),
              Text(l['seImagesNote'], style: muted),
              if (_detail != null) ...[
                const SizedBox(height: ZSpace.xs),
                Text('${l['seImagesCount']}: ${_detail!.imageCount}', key: const Key('se-image-count'), style: t.bodyMedium),
                Text('${l['seSpecialists']}: ${_detail!.specialistCount}', key: const Key('se-specialist-count'), style: t.bodyMedium),
              ],
            ],
          ),
        ),
        _card(
          key: 'se-extra',
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _title2(l['seExtra']),
              _switch('se-active', l['seActive'], _active, (v) => setState(() => _active = v)),
              _switch('se-featured', l['seFeatured'], _featured, (v) => setState(() => _featured = v)),
              _switch('se-online', l['seOnlinePayment'], _onlinePayment, (v) => setState(() => _onlinePayment = v)),
              _switch('se-visit', l['seRequiresVisit'], _requiresVisit, (v) => setState(() => _requiresVisit = v)),
              if (!_create) Text(l['seDeleteNote'], key: const Key('se-delete-note'), style: muted),
            ],
          ),
        ),
        _card(key: 'se-attributes', ServiceAttributesCard(model: _attrs, editable: _editable && !_busy, onChanged: _mark)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final t = Theme.of(context).textTheme;
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(ZSpace.sm, ZSpace.xs, ZSpace.md, ZSpace.sm),
      child: Row(
        children: [
          IconButton(key: const Key('se-back'), icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.of(context).maybePop(false)),
          Expanded(
            child: Text(
              _create ? l['seCreateTitle'] : l['seEditTitle'],
              key: const Key('se-title-text'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    if (_loading) {
      return Column(children: [
        header,
        Expanded(child: ListView(padding: const EdgeInsets.all(ZSpace.md), children: [for (var i = 0; i < 3; i++) const Padding(padding: EdgeInsets.only(bottom: ZSpace.md), child: ZSkeleton(height: 96))])),
      ]);
    }
    if (_loadFailed) {
      return Column(children: [
        header,
        Expanded(child: ZErrorState(key: const Key('se-error'), title: l['seLoadFailed'], message: failureText(l, _loadError!), retryLabel: l['retry'], onRetry: _load)),
      ]);
    }
    final actions = Wrap(
      spacing: ZSpace.sm,
      runSpacing: ZSpace.sm,
      children: [
        if (_editable)
          FilledButton.icon(
            key: const Key('se-save'),
            style: inlineButton,
            onPressed: _busy ? null : _save,
            icon: const Icon(Icons.check),
            label: Text(_create ? l['seSave'] : l['seSaveChanges']),
          ),
        OutlinedButton(
          key: const Key('se-cancel'),
          style: inlineButton,
          onPressed: _busy ? null : () => Navigator.of(context).maybePop(false),
          child: Text(_create ? l['cancel'] : l['seCancelChanges']),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final wide = box.maxWidth >= 900;
              return SingleChildScrollView(
                key: const Key('se-scroll'),
                padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!_editable)
                      Padding(padding: const EdgeInsets.only(bottom: ZSpace.sm), child: Text(l['seReadOnly'], key: const Key('se-readonly'), style: t.bodyMedium)),
                    if (wide)
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 3, child: _basic(l)), const SizedBox(width: ZSpace.md), Expanded(flex: 2, child: _side(l))])
                    else ...[_basic(l), _side(l)],
                    if (_error != null)
                      Padding(padding: const EdgeInsets.only(bottom: ZSpace.sm), child: Text(_error!, key: const Key('se-save-error'), style: TextStyle(color: ZangarColors.of(context).danger))),
                    actions,
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
