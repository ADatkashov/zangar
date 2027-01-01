import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'service_deactivation.dart';
import 'service_counters_card.dart';
import 'service_price_step.dart';
import 'service_extras_card.dart';
import 'service_photos.dart';
import 'service_type_row.dart';
import 'service_v31.dart';
import 'service_wizard_layout.dart';
import 'strings.dart';
import 'unsaved_changes_guard.dart';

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

  /// Visible photos of the gallery; null until the server answered.
  int? _photoCount;

  late final _visit = TextEditingController(text: (widget.existing?.visitFee ?? 0) > 0 ? '${widget.existing!.visitFee}' : '');
  late ServiceType _type = widget.existing?.serviceType ?? ServiceType.home;
  late List<ServiceAddon> _addons = widget.existing?.addons ?? const [];

  @override
  void initState() {
    super.initState();
    _loadCategories();
    _loadPhotoCount();
  }

  Future<void> _loadCategories() async {
    try {
      final c = await widget.api.categories();
      if (mounted) setState(() => _categories = c);
    } catch (_) {
      // an existing category stays; without one the row asks again when tapped
    }
  }

  Future<void> _loadPhotoCount() async {
    final id = widget.existing?.id;
    if (id == null) return;
    try {
      final rows = await widget.api.gallery(id);
      if (mounted) setState(() => _photoCount = rows.where((g) => g.available).length);
    } catch (_) {
      // the row stays without a count
    }
  }

  Future<void> _openPhotos() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ServicePhotosScreen(api: widget.api, serviceId: widget.existing!.id, picker: widget.photoPicker, uploader: widget.photoUploader),
      ),
    );
    if (mounted) await _loadPhotoCount();
  }

  Future<void> _pickCategory() async {
    final s = Strings.of(context);
    if (_categories.isEmpty) await _loadCategories();
    if (!mounted || _categories.isEmpty) return;
    final picked = await showServiceSheet<String>(
      context,
      title: s['svcCategory'],
      children: (context) => [
        for (final c in _categories) ZV31ListRow(key: Key('svc-category-${c.id}'), title: c.title(s.lang), onTap: () => Navigator.pop(context, c.id)),
      ],
    );
    if (picked != null && mounted) {
      setState(() {
        _category = picked;
        _invalid = {..._invalid}..remove('category');
      });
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
      _visit,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  OfferInput? _validated() {
    final bad = <String>{};
    final price = int.tryParse(_price.text.trim());
    if (_category == null) bad.add('category');
    if (_title.text.trim().isEmpty) bad.add('title');
    if (_summary.text.trim().isEmpty) bad.add('summary');
    if (_master.text.trim().isEmpty) bad.add('master');
    if (price == null || price < 0 || price > 100000000) bad.add('price');
    if (!_hhmm.hasMatch(_start.text.trim())) bad.add('start');
    if (!_hhmm.hasMatch(_end.text.trim())) bad.add('end');
    final visit = parseVisitFee(_visit.text);
    if (visit == null) bad.add('visit');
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
      serviceType: _type,
      visitFee: visit!,
    );
  }

  Future<void> _save() async {
    if (_sending) return;
    final s = Strings.of(context);
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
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
      final id = created?.id ?? e!.id;
      if (_addons.isNotEmpty || (e?.addons.isNotEmpty ?? false)) {
        try {
          await widget.api.replaceAddons(id, _addons);
        } catch (_) {
          messenger.showSnackBar(SnackBar(content: Text(s['svcAddonsFailed'])));
        }
      }
      // A freshly created service is handed back so the caller can confirm publication.
      if (mounted) nav.pop(created);
    } on ServicesApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = s[_saveErrorKey(e)];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = s['svcSaveFailed'];
      });
    }
  }

  static String _saveErrorKey(ServicesApiException e) {
    if (e.serviceArchived) return 'svcArchivedLocked';
    if (e.scheduleLocked) return 'svcScheduleLocked';
    if (e.invalidHours) return 'svcInvalidHours';
    if (e.cityRequired) return 'svcCityRequired';
    if (e.invalidCity) return 'svcCityRejected';
    if (e.notFound) return 'svcGone';
    return 'svcSaveFailed';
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
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e is ServicesApiException && e.serviceArchived ? s['svcArchivedLocked'] : s['svcSaveFailed'];
      });
    }
  }

  @override
  Widget build(BuildContext context) => UnsavedChangesGuard(
    controllers: [_title, _summary, _price, _master, _included, _start, _end, _visit],
    extraDirty: _type != (widget.existing?.serviceType ?? ServiceType.home) || _addons.length != (widget.existing?.addons.length ?? 0),
    child: ServicePage(
      title: Strings.of(context)[widget.existing == null ? 'svcAdd' : 'svcEditingTitle'],
      builder: _body,
      bottom: _actions,
    ),
  );

  Widget _actions(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(_error!, key: const Key('svc-error'), maxLines: 4, overflow: TextOverflow.ellipsis, style: ZV31Text.captionStrong.copyWith(color: z.dangerFg)),
          ),
        FilledButton(key: const Key('svc-save'), onPressed: _sending ? null : _save, child: Text(s['svcSaveChanges'])),
      ],
    );
  }

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    String? err(String k, String key) => _invalid.contains(k) ? s[key] : null;
    Widget text(String key, String label, TextEditingController c, String field, {String errorKey = 'svcRequired', int? max, int maxLines = 1, TextInputType? keyboard, String? helper}) => ServiceField(
      label: label,
      child: TextField(
        key: Key(key),
        controller: c,
        maxLength: max,
        minLines: 1,
        maxLines: maxLines,
        keyboardType: keyboard,
        decoration: InputDecoration(counterText: '', helperText: helper, helperMaxLines: 2, errorText: err(field, errorKey), errorMaxLines: 2),
      ),
    );
    final category = _categories.where((c) => c.id == _category).firstOrNull;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      children: [
        text('svc-title', s['svcNameShort'], _title, 'title', max: 120),
        if (_categories.isNotEmpty || _category == null)
          ZV31ListRow(key: const Key('svc-category'), title: s['svcCategory'], subtitle: category?.title(s.lang) ?? s['svcNoCategory'], onTap: _pickCategory),
        if (_invalid.contains('category'))
          Text(s['wizPickCategoryFirst'], key: const Key('svc-category-error'), style: ZV31Text.captionStrong.copyWith(color: z.dangerFg)),
        text('svc-summary', s['svcDescShort'], _summary, 'summary', max: 500, maxLines: 5),
        text('svc-price', s['svcPriceTenge'], _price, 'price', errorKey: 'svcPriceInvalid', keyboard: TextInputType.number),
        ServiceField(
          label: s['svcDurationMin'],
          child: DropdownButtonFormField<int>(
            key: const Key('svc-slot'),
            initialValue: _slot,
            isExpanded: true,
            items: [for (final m in {...ServicePriceStep.slotChoices, _slot}.toList()..sort()) DropdownMenuItem(value: m, child: Text('$m'))],
            onChanged: (v) => setState(() => _slot = v ?? _slot),
          ),
        ),
        if (widget.existing != null) ...[
          ZV31ListRow(
            key: const Key('svc-photos-row'),
            title: s['svcPhotosRow'],
            subtitle: _photoCount == null ? null : s['svcPhotoCount'].replaceFirst('{n}', '$_photoCount'),
            leading: const ServiceTile(Icons.image_outlined),
            onTap: _openPhotos,
          ),
          SwitchListTile(
            key: const Key('svc-toggle'),
            contentPadding: EdgeInsets.zero,
            title: Text(s['svcActiveTitle'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
            subtitle: Text(s[_active ? 'svcVisibleHint' : 'svcHiddenHint'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            value: _active,
            onChanged: _sending ? null : (_) => _toggle(),
          ),
        ] else
          wizardInfo(context, s['svcPhotosAfterCreate']),
        const SizedBox(height: 16),
        Text(s['svcMoreSection'], style: ZV31Text.section.copyWith(color: z.ink)),
        const SizedBox(height: 12),
        text('svc-included', s['svcIncluded'], _included, 'included', errorKey: 'svcIncludedInvalid', maxLines: 6, keyboard: TextInputType.multiline, helper: s['svcIncludedHelp']),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: text('svc-start', s['svcHoursFrom'], _start, 'start', errorKey: 'svcTimeInvalid', keyboard: TextInputType.datetime)),
            const SizedBox(width: 12),
            Expanded(child: text('svc-end', s['svcHoursTo'], _end, 'end', errorKey: 'svcTimeInvalid', keyboard: TextInputType.datetime)),
          ],
        ),
        KeyedSubtree(key: const Key('svc-type'), child: ServiceTypeRow(type: _type, onChanged: (t) => setState(() => _type = t))),
        text('svc-master', s['svcMaster'], _master, 'master', max: 120),
        ServiceVisitFee(visitFee: _visit, invalid: _invalid.contains('visit')),
        const SizedBox(height: 8),
        ServiceAddonsSection(addons: _addons, onAddons: (a) => setState(() => _addons = a)),
        const SizedBox(height: 16),
        if (widget.existing != null) ServiceCountersCard(api: widget.api, serviceId: widget.existing!.id),
      ],
    );
  }
}

final _hhmm = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');
