import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../catalog/catalog_api.dart';
import '../../catalog/service_editor_api.dart';
import '../../partners/partners_api.dart';
import '../catalog/catalog_v31.dart';
import '../localization/loc.dart';
import '../people_v31.dart';
import '../wired/failure.dart';
import 'service_attributes.dart';
import 'service_key.dart';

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

  /// A context below the V3.1 theme, for the builders of this state.
  BuildContext? _themed;
  ZV31 get _z => ZV31.of(_themed!);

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

  Widget _title2(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(text, style: ZV31Text.subtitle.copyWith(color: _z.ink)),
  );

  Widget _text(
    String key,
    TextEditingController c,
    String label, {
    int? max,
    int minLines = 1,
    int lines = 1,
    String? error,
    String? helper,
    bool digits = false,
    bool showCount = false,
  }) => V31Labelled(
    label,
    child: TextField(
      key: Key(key),
      controller: c,
      enabled: _editable && !_busy,
      maxLength: max,
      minLines: minLines,
      maxLines: lines,
      style: ZV31Text.bodyStrong.copyWith(color: _z.ink),
      keyboardType: digits ? TextInputType.number : (lines > 1 ? TextInputType.multiline : TextInputType.text),
      onChanged: (_) => _mark(),
      decoration: InputDecoration(
        errorText: error,
        errorMaxLines: 2,
        helperText: helper,
        helperMaxLines: 2,
        counterText: showCount ? null : '',
      ),
    ),
  );

  String? _req(TextEditingController c, Loc l) => _submitted && c.text.trim().isEmpty ? l['seRequired'] : null;

  Widget _dropdown<T>(String key, String label, T? value, Map<T, String> items, ValueChanged<T?> onChanged, {String? error}) =>
      V31Labelled(
        label,
        child: DropdownButtonFormField<T>(
          key: Key(key),
          initialValue: items.containsKey(value) ? value : null,
          isExpanded: true,
          style: ZV31Text.bodyStrong.copyWith(color: _z.ink),
          decoration: InputDecoration(errorText: error),
          items: [for (final e in items.entries) DropdownMenuItem<T>(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
          onChanged: _editable && !_busy ? (v) {
            onChanged(v);
            _mark();
          } : null,
        ),
      );

  Widget _switch(String key, String label, bool value, ValueChanged<bool> onChanged) => KeyedSubtree(
    key: Key(key),
    child: V31Toggle(
      label: label,
      value: value,
      onChanged: _editable && !_busy ? (v) {
        onChanged(v);
        _mark();
      } : null,
    ),
  );

  /// Two fields side by side, stacked when there is no room.
  Widget _pair(Widget first, Widget second) => LayoutBuilder(
    builder: (context, box) => box.maxWidth >= 520
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Expanded(child: first), const SizedBox(width: 12), Expanded(child: second)],
          )
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [first, second]),
  );

  Widget _basic(Loc l) {
    final context = _themed!;
    final cats = {for (final c in _categories) c.id: c.title(l.lang)};
    final cities = {for (final c in _cities) c.slug: c.name, ?_city: _cities.where((c) => c.slug == _city).map((c) => c.name).firstOrNull ?? _city!};
    final partners = {for (final p in _partners) p.id: p.tradeName ?? p.name};
    final duration = _text('se-duration', _duration, l['seDuration'], digits: true,
        helper: catText(context, 'durationHint'), error: _submitted && _int(_duration, 15, 480) == null ? l['seDurationBad'] : null);
    final Widget partner;
    if (_create) {
      partner = _partners.isEmpty
          ? V31Labelled(
              l['sePartner'],
              child: Text(l['seNoPartners'], key: const Key('se-no-partners'), style: ZV31Text.body.copyWith(color: _z.dangerFg)),
            )
          : _dropdown<String>('se-partner', l['sePartner'], _partnerId, partners, (v) => setState(() => _partnerId = v),
              error: _submitted && _partnerId == null ? l['seRequired'] : null);
    } else if (_detail != null) {
      partner = V31Labelled(
        l['sePartner'],
        child: InputDecorator(
          decoration: InputDecoration(enabled: false, helperText: l['sePartnerFixed'], helperMaxLines: 2),
          child: Text(_detail!.partnerName, key: const Key('se-partner-name'), style: ZV31Text.bodyStrong.copyWith(color: _z.ink)),
        ),
      );
    } else {
      partner = const SizedBox.shrink();
    }
    return PCard(
      key: const Key('se-basic'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title2(catText(context, 'mainInfo')),
          _text('se-title', _title, l['seTitleRu'], max: 120, error: _req(_title, l)),
          _pair(
            _dropdown<String>('se-category', l['seCategory'], _categoryId, cats, (v) => setState(() => _categoryId = v),
                error: _submitted && _categoryId == null ? l['seRequired'] : null),
            _dropdown<String>('se-city', l['seCity'], _city, cities, (v) => setState(() => _city = v),
                error: _submitted && _city == null ? l['seRequired'] : null),
          ),
          _pair(
            _dropdown<String>('se-price-type', l['sePriceType'], _priceType, {for (final e in _priceTypes.entries) e.key: l[e.value]}, (v) => setState(() => _priceType = v ?? 'from')),
            _text('se-price', _price, l['sePrice'], digits: true, error: _submitted && _int(_price, 0, 100000000) == null ? l['sePriceBad'] : null),
          ),
          _pair(duration, partner),
          _text('se-summary', _summary, l['seSummary'], max: 500, lines: 4, error: _req(_summary, l), showCount: true),
          _text('se-warranty', _warranty, l['seWarranty'], digits: true, error: _submitted && !_warrantyOk ? l['seWarrantyBad'] : null),
          ExpansionTile(
            key: const Key('se-translations'),
            tilePadding: EdgeInsets.zero,
            shape: const Border(),
            collapsedShape: const Border(),
            title: Text(l['seTranslations'], style: ZV31Text.label.copyWith(color: _z.ink)),
            children: [
              _text('se-title-kk', _titleKk, l['seTitleKk'], max: 120),
              _text('se-title-en', _titleEn, l['seTitleEn'], max: 120),
              _text('se-summary-kk', _summaryKk, l['seSummaryKk'], max: 500, lines: 4, showCount: true),
              _text('se-summary-en', _summaryEn, l['seSummaryEn'], max: 500, lines: 4, showCount: true),
            ],
          ),
        ],
      ),
    );
  }

  /// Parameters, attributes, notes and the save actions, as one card (127:250774).
  Widget _side(Loc l, Widget actions) {
    final context = _themed!;
    final muted = ZV31Text.caption.copyWith(color: _z.inkMuted);
    return PCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            key: const Key('se-extra'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _title2(catText(context, 'serviceParams')),
              _switch('se-visit', l['seRequiresVisit'], _requiresVisit, (v) => setState(() => _requiresVisit = v)),
              _switch('se-online', l['seOnlinePayment'], _onlinePayment, (v) => setState(() => _onlinePayment = v)),
              _switch('se-active', l['seActive'], _active, (v) => setState(() => _active = v)),
              _switch('se-featured', l['seFeatured'], _featured, (v) => setState(() => _featured = v)),
            ],
          ),
          const SizedBox(height: 12),
          KeyedSubtree(
            key: const Key('se-attributes'),
            child: ServiceAttributesCard(model: _attrs, editable: _editable && !_busy, onChanged: _mark),
          ),
          const SizedBox(height: 12),
          Column(
            key: const Key('se-images'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l['seImagesNote'], style: muted),
              if (_detail != null) ...[
                Text('${l['seImagesCount']}: ${_detail!.imageCount}', key: const Key('se-image-count'), style: muted),
                Text('${l['seSpecialists']}: ${_detail!.specialistCount}', key: const Key('se-specialist-count'), style: muted),
              ],
              if (!_create) Text(l['seDeleteNote'], key: const Key('se-delete-note'), style: muted),
            ],
          ),
          const SizedBox(height: 12),
          actions,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PeopleTheme(builder: _page);

  Widget _page(BuildContext context) {
    _themed = context;
    final l = Loc.of(context);
    final header = Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(color: _z.surface, border: Border(bottom: BorderSide(color: _z.divider))),
      child: Row(
        children: [
          IconButton(key: const Key('se-back'), icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.of(context).maybePop(false)),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              _create ? l['seCreateTitle'] : l['seEditTitle'],
              key: const Key('se-title-text'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: ZV31Text.title.copyWith(color: _z.ink),
            ),
          ),
        ],
      ),
    );
    if (_loading) {
      return Column(children: [
        header,
        Expanded(child: ListView(padding: const EdgeInsets.all(ZSpace.md), children: [ZV31Skeleton(label: l['seEditTitle'])])),
      ]);
    }
    if (_loadFailed) {
      return Column(children: [
        header,
        Expanded(
          child: SingleChildScrollView(
            child: ZV31State.error(key: const Key('se-error'), title: l['seLoadFailed'], body: failureText(l, _loadError!), action: l['retry'], onAction: _load),
          ),
        ),
      ]);
    }
    const size = WidgetStatePropertyAll(Size(48, 48));
    final actions = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null)
          Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_error!, key: const Key('se-save-error'), style: ZV31Text.body.copyWith(color: _z.dangerFg))),
        if (_editable)
          FilledButton(
            key: const Key('se-save'),
            style: const ButtonStyle(minimumSize: size),
            onPressed: _busy ? null : _save,
            child: Text(_create ? l['seSave'] : l['seSaveChanges'], textAlign: TextAlign.center),
          ),
        const SizedBox(height: 8),
        OutlinedButton(
          key: const Key('se-cancel'),
          style: outlineButton(context),
          onPressed: _busy ? null : () => Navigator.of(context).maybePop(false),
          child: Text(_create ? l['cancel'] : l['seCancelChanges'], textAlign: TextAlign.center),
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
              final padding = wide ? 24.0 : ZSpace.md;
              return SingleChildScrollView(
                key: const Key('se-scroll'),
                padding: EdgeInsets.all(padding),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1136),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!_editable)
                          Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(l['seReadOnly'], key: const Key('se-readonly'), style: ZV31Text.body.copyWith(color: _z.ink))),
                        if (wide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: _basic(l)),
                              const SizedBox(width: 16),
                              SizedBox(width: box.maxWidth >= 1100 ? 420 : 360, child: _side(l, actions)),
                            ],
                          )
                        else ...[_basic(l), const SizedBox(height: 16), _side(l, actions)],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
