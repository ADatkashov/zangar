import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'biz_chrome.dart';
import 'service_deactivation.dart';
import 'service_counters_card.dart';
import 'service_details_step.dart';
import 'service_extras_card.dart';
import 'service_field.dart';
import 'service_photos.dart';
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

  late final _visit = TextEditingController(text: (widget.existing?.visitFee ?? 0) > 0 ? '${widget.existing!.visitFee}' : '');
  late ServiceType _type = widget.existing?.serviceType ?? ServiceType.home;
  late List<ServiceAddon> _addons = widget.existing?.addons ?? const [];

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
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    String? err(String k, String key) => _invalid.contains(k) ? s[key] : null;
    return UnsavedChangesGuard(controllers: [_title, _summary, _price, _master, _included, _start, _end, _visit], extraDirty: _type != (widget.existing?.serviceType ?? ServiceType.home) || _addons.length != (widget.existing?.addons.length ?? 0), child: Scaffold(
      appBar: BizAppBar(
        title: Text(
          widget.existing == null ? s['svcAdd'] : s['svcEditingTitle'],
        ),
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
            const SizedBox(height: ZSpace.md),
          ] else ...[
            Text(
              s['svcPhotosTitle'],
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: ZSpace.xs),
            Text(s['svcPhotosAfterCreate'], style: TextStyle(color: z.muted)),
            const SizedBox(height: ZSpace.md),
          ],
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LabeledField(
                  label: s['wizNameLabel'],
                  isRequired: true,
                  child: TextField(key: const Key('svc-title'), controller: _title, maxLength: 120, decoration: InputDecoration(errorText: err('title', 'svcRequired'))),
                ),
                if (_categories.isNotEmpty) ...[
                  LabeledField(
                    label: s['svcCategory'],
                    child: DropdownButtonFormField<String?>(
                      key: const Key('svc-category'),
                      initialValue: _categories.any((c) => c.id == _category) ? _category : null,
                      isExpanded: true,
                      decoration: InputDecoration(prefixIcon: Icon(Icons.layers_outlined, color: z.primary)),
                      items: [
                        DropdownMenuItem<String?>(value: null, child: Text(s['svcNoCategory'])),
                        for (final c in _categories) DropdownMenuItem<String?>(value: c.id, child: Text(c.title(s.lang))),
                      ],
                      onChanged: (v) => setState(() => _category = v),
                    ),
                  ),
                  const SizedBox(height: ZSpace.md),
                ],
                LabeledField(
                  label: s['svcDescriptionLabel'],
                  isRequired: true,
                  child: TextField(key: const Key('svc-summary'), controller: _summary, maxLength: 500, maxLines: 3, decoration: InputDecoration(errorText: err('summary', 'svcRequired'))),
                ),
                // Ref 42: cost and duration side by side.
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: LabeledField(
                        label: s['svcPriceLabel'],
                        isRequired: true,
                        child: TextField(
                          key: const Key('svc-price'),
                          controller: _price,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(prefixText: '${s['svcFrom']} ', suffixText: '₸', errorText: err('price', 'svcPriceInvalid')),
                        ),
                      ),
                    ),
                    const SizedBox(width: ZSpace.md),
                    Expanded(
                      child: LabeledField(
                        label: s['svcDurationLabel'],
                        isRequired: true,
                        child: DropdownButtonFormField<int>(
                          key: const Key('svc-slot'),
                          initialValue: _slot,
                          isExpanded: true,
                          items: [for (final m in {...ServiceDetailsStep.slotChoices, _slot}.toList()..sort()) DropdownMenuItem(value: m, child: Text(formatServiceDuration(s, m)))],
                          onChanged: (v) => setState(() => _slot = v ?? _slot),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.md),
                LabeledField(
                  label: s['svcType'],
                  isRequired: true,
                  child: DropdownButtonFormField<ServiceType>(
                    key: const Key('svc-type'),
                    initialValue: _type,
                    isExpanded: true,
                    decoration: InputDecoration(prefixIcon: Icon(Icons.home_outlined, color: z.primary)),
                    items: [
                      for (final (type, label) in const [(ServiceType.home, 'svcTypeHomeVisit'), (ServiceType.office, 'svcTypeOffice'), (ServiceType.both, 'svcTypeBoth')])
                        DropdownMenuItem(value: type, child: Text(s[label], key: Key('svc-type-${type.name}'), overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) => setState(() => _type = v ?? _type),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          LabeledField(
            label: s['svcMaster'],
            isRequired: true,
            child: TextField(key: const Key('svc-master'), controller: _master, maxLength: 120, decoration: InputDecoration(errorText: err('master', 'svcRequired'))),
          ),
          const SizedBox(height: ZSpace.sm),
          LabeledField(
            label: s['svcIncluded'],
            child: TextField(
              key: const Key('svc-included'),
              controller: _included,
              minLines: 2,
              maxLines: 6,
              decoration: InputDecoration(helperText: s['svcIncludedHelp'], errorText: err('included', 'svcIncludedInvalid')),
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: LabeledField(
                  label: s['svcFromTime'],
                  child: TextField(key: const Key('svc-start'), controller: _start, keyboardType: TextInputType.datetime, decoration: InputDecoration(errorText: err('start', 'svcTimeInvalid'))),
                ),
              ),
              const SizedBox(width: ZSpace.md),
              Expanded(
                child: LabeledField(
                  label: s['svcToTime'],
                  child: TextField(key: const Key('svc-end'), controller: _end, keyboardType: TextInputType.datetime, decoration: InputDecoration(errorText: err('end', 'svcTimeInvalid'))),
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.lg),
          ServiceExtrasCard(visitFee: _visit, visitInvalid: _invalid.contains('visit'), addons: _addons, onAddons: (a) => setState(() => _addons = a)),
          const SizedBox(height: ZSpace.lg),
          if (widget.existing != null) ServiceCountersCard(api: widget.api, serviceId: widget.existing!.id),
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
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(s['svcSaveChanges']),
          ),
        ),
      ),
    ));
  }
}

final _hhmm = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');
