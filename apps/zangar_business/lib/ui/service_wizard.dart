import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'biz_chrome.dart';
import 'service_photos.dart';
import 'services_screen.dart' show formatPrice;
import 'strings.dart';

final _hhmmRe = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

/// Five-step "add a service" wizard (refs 34-38): category, details, price, photos, review.
/// Every field maps to the existing `POST /partner/services` contract; photos are picked locally
/// and uploaded through the gallery endpoints right after the service exists.
class ServiceWizardScreen extends StatefulWidget {
  const ServiceWizardScreen({
    super.key,
    required this.api,
    this.initialCategory,
    this.photoPicker,
    this.photoUploader,
  });
  final ServicesApi api;
  final String? initialCategory;
  final ServicePhotoPicker? photoPicker;
  final ServicePhotoUploader? photoUploader;

  @override
  State<ServiceWizardScreen> createState() => _ServiceWizardScreenState();
}

class _ServiceWizardScreenState extends State<ServiceWizardScreen> {
  static const slotChoices = [15, 30, 45, 60, 90, 120, 180];
  static const maxPhotos = 10;
  final _title = TextEditingController();
  final _summary = TextEditingController();
  final _price = TextEditingController();
  final _master = TextEditingController();
  final _included = TextEditingController();
  final _start = TextEditingController(text: '09:00');
  final _end = TextEditingController(text: '20:00');
  final _search = TextEditingController();
  int _slot = 60;
  int _step = 0;
  String? _category;
  List<ServiceCategory> _categories = const [];
  bool _categoriesLoaded = false;
  final _photos = <PickedServicePhoto>[];
  bool _sending = false;
  String? _error;
  String? _photoError;
  Set<String> _invalid = {};
  late final ServicePhotoPicker _picker =
      widget.photoPicker ?? SystemServicePhotoPicker();
  late final ServicePhotoUploader _uploader =
      widget.photoUploader ?? HttpServicePhotoUploader();

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory;
    widget.api
        .categories()
        .then((c) {
          if (mounted) {
            setState(() {
              _categories = c;
              _categoriesLoaded = true;
            });
          }
        })
        .catchError((_) {
          // the category is optional on the server: the wizard stays usable without the list
          if (mounted) setState(() => _categoriesLoaded = true);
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
      _search,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> get _includedLines => [
    for (final l in _included.text.split('\n'))
      if (l.trim().isNotEmpty) l.trim(),
  ];

  bool _validateStep(int step) {
    final bad = <String>{};
    switch (step) {
      case 0:
        final missing =
            _categories.isNotEmpty &&
            !_categories.any((c) => c.id == _category);
        if (missing) bad.add('category');
      case 1:
        if (_title.text.trim().isEmpty) bad.add('title');
        if (_summary.text.trim().isEmpty) bad.add('summary');
        if (_master.text.trim().isEmpty) bad.add('master');
        if (!_hhmmRe.hasMatch(_start.text.trim())) bad.add('start');
        if (!_hhmmRe.hasMatch(_end.text.trim())) bad.add('end');
        final lines = _includedLines;
        if (lines.length > 12 || lines.any((l) => l.length > 120)) {
          bad.add('included');
        }
      case 2:
        final price = int.tryParse(_price.text.trim());
        if (price == null || price < 0 || price > 100000000) bad.add('price');
    }
    setState(() => _invalid = bad);
    return bad.isEmpty;
  }

  void _next() {
    if (_sending) return;
    if (!_validateStep(_step)) return;
    setState(() {
      _error = null;
      _step++;
    });
  }

  void _back() {
    if (_sending) return;
    if (_step == 0) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() {
      _invalid = {};
      _step--;
    });
  }

  Future<void> _addPhoto() async {
    if (_photos.length >= maxPhotos) return;
    final s = Strings.of(context);
    PickedServicePhoto? picked;
    try {
      picked = await _picker.pick();
    } catch (_) {
      if (mounted) setState(() => _photoError = s['svcPhotoFailed']);
      return;
    }
    if (picked == null || !mounted) return;
    final type = sniffGalleryImageType(picked.bytes);
    if (type == null || picked.bytes.length > maxGalleryPhotoBytes) {
      setState(() => _photoError = s['svcPhotosInvalid']);
      return;
    }
    final bytes = picked.bytes;
    setState(() {
      _photoError = null;
      _photos.add(PickedServicePhoto(bytes, type));
    });
  }

  Future<void> _publish() async {
    if (_sending) return;
    for (final step in [0, 1, 2]) {
      if (!_validateStep(step)) {
        setState(() => _step = step);
        return;
      }
    }
    final s = Strings.of(context);
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final created = await widget.api.create(
        OfferInput(
          title: _title.text,
          summary: _summary.text,
          priceFrom: int.parse(_price.text.trim()),
          masterName: _master.text,
          included: _includedLines,
          workStart: _start.text.trim(),
          workEnd: _end.text.trim(),
          slotMinutes: _slot,
          categoryId: _category,
        ),
      );
      var failed = 0;
      for (final photo in _photos) {
        try {
          final reserved = await widget.api.requestGalleryUpload(
            created.id,
            contentType: photo.contentType,
            sizeBytes: photo.bytes.length,
          );
          await _uploader.put(
            reserved.uploadUrl,
            photo.bytes,
            photo.contentType,
          );
          await widget.api.confirmGalleryUpload(
            created.id,
            contentType: photo.contentType,
            sizeBytes: photo.bytes.length,
            revision: reserved.revision,
          );
        } catch (_) {
          failed++;
        }
      }
      if (failed > 0) {
        messenger.showSnackBar(SnackBar(content: Text(s['svcPhotoFailed'])));
      }
      if (mounted) nav.pop(created);
    } on ServicesApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e.invalidHours ? s['svcInvalidHours'] : s['svcSaveFailed'];
        if (e.invalidHours) _step = 1;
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
    final last = _step == 4;
    return PopScope(
      canPop: _step == 0 || _sending,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step > 0) _back();
      },
      child: Scaffold(
        body: Column(
          children: [
            Expanded(
              child: ListView(
                key: ValueKey('wiz-body-$_step'),
                padding: EdgeInsets.zero,
                children: [
                  BizHeader(
                    title: s['wizTitle'],
                    subtitle: s['wizStep'].replaceAll('{n}', '${_step + 1}'),
                    onBack: _back,
                    bottom: _Stepper(
                      step: _step,
                      labels: [
                        s['wizSCategory'],
                        s['wizSDetails'],
                        s['wizSPrice'],
                        s['wizSPhoto'],
                        s['wizSReview'],
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(ZSpace.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        switch (_step) {
                          0 => _categoryStep(s),
                          1 => _card(_detailsStep(s)),
                          2 => _card(_priceStep(s)),
                          3 => _card(_photoStep(s)),
                          _ => _reviewStep(s),
                        },
                        if (_error != null) ...[
                          const SizedBox(height: ZSpace.md),
                          Text(
                            _error!,
                            key: const Key('svc-error'),
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: ZangarColors.of(context).danger,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  ZSpace.md,
                  ZSpace.xs,
                  ZSpace.md,
                  ZSpace.sm,
                ),
                child: Row(
                  children: [
                    if (_step > 0) ...[
                      Expanded(
                        child: OutlinedButton(
                          key: const Key('wiz-back'),
                          onPressed: _sending ? null : _back,
                          child: Text(s['wizBack']),
                        ),
                      ),
                      const SizedBox(width: ZSpace.sm),
                    ],
                    Expanded(
                      flex: _step > 0 ? 2 : 1,
                      child: FilledButton(
                        key: Key(last ? 'svc-publish' : 'wiz-next'),
                        onPressed: _sending ? null : (last ? _publish : _next),
                        child: _sending
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(last ? s['wizPublish'] : s['wizNext']),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(bottom: ZSpace.sm),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleLarge
          ?.copyWith(fontWeight: FontWeight.w700),
    ),
  );

  Widget _card(Widget child) {
    final z = ZangarColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: z.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: z.outline.withValues(alpha: .6)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x142A0C8C),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Padding(padding: const EdgeInsets.all(ZSpace.md), child: child),
    );
  }

  Widget _infoBox(String text) {
    final z = ZangarColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: z.primaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(ZSpace.sm + 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, size: 20, color: z.primary),
            const SizedBox(width: ZSpace.sm),
            Expanded(
              child: Text(text, style: Theme.of(context).textTheme.bodySmall),
            ),
          ],
        ),
      ),
    );
  }

  // ---- step 1: category -------------------------------------------------
  IconData _categoryIcon(ServiceCategory c) {
    final t = '${c.titleRu} ${c.titleEn}'.toLowerCase();
    if (t.contains('сантех') || t.contains('plumb')) return Icons.plumbing;
    if (t.contains('электр') || t.contains('electr')) {
      return Icons.bolt_outlined;
    }
    if (t.contains('кондиц') || t.contains('climate') || t.contains('air')) {
      return Icons.ac_unit;
    }
    if (t.contains('отдел') || t.contains('finish')) {
      return Icons.format_paint_outlined;
    }
    if (t.contains('ремонт') || t.contains('repair')) {
      return Icons.build_outlined;
    }
    if (t.contains('техник') || t.contains('appliance')) {
      return Icons.kitchen_outlined;
    }
    if (t.contains('мебел') || t.contains('furnit')) {
      return Icons.chair_outlined;
    }
    if (t.contains('сад') || t.contains('garden')) return Icons.yard_outlined;
    if (t.contains('уборк') || t.contains('clean')) {
      return Icons.cleaning_services_outlined;
    }
    return Icons.category_outlined;
  }

  Widget _categoryStep(Strings s) {
    final z = ZangarColors.of(context);
    final q = _search.text.trim().toLowerCase();
    final shown = [
      for (final c in _categories)
        if (q.isEmpty || c.title(s.lang).toLowerCase().contains(q)) c,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(s['wizPickCategory']),
        TextField(
          key: const Key('wiz-category-search'),
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: s['svcCategorySearch'],
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: z.primaryContainer.withValues(alpha: .5),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: ZSpace.sm),
        if (!_categoriesLoaded)
          const Padding(
            padding: EdgeInsets.all(ZSpace.lg),
            child: Center(child: CircularProgressIndicator()),
          )
        else
          for (final c in shown) ...[
            _categoryTile(c, z, s),
            const SizedBox(height: ZSpace.sm),
          ],
        if (_invalid.contains('category'))
          Text(
            s['wizPickCategoryFirst'],
            key: const Key('wiz-category-error'),
            style: TextStyle(color: z.danger, fontWeight: FontWeight.w600),
          ),
      ],
    );
  }

  Widget _categoryTile(ServiceCategory c, ZangarColors z, Strings s) {
    final selected = _category == c.id;
    return Material(
      color: selected ? z.primaryContainer : z.card,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: Key('wiz-category-${c.id}'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() {
          _category = c.id;
          _invalid = {};
        }),
        child: Ink(
          decoration: BoxDecoration(
            color: ZangarColors.of(context).card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? z.primary : z.outline.withValues(alpha: .6),
              width: selected ? 1.5 : 1,
            ),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: ZSpace.md,
            vertical: ZSpace.sm + 2,
          ),
          child: Row(
            children: [
              Icon(_categoryIcon(c), color: z.primary, size: 26),
              const SizedBox(width: ZSpace.md),
              Expanded(
                child: Text(
                  c.title(s.lang),
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              selected
                  ? Icon(Icons.check_circle, color: z.primary)
                  : Icon(Icons.chevron_right, color: z.muted),
            ],
          ),
        ),
      ),
    );
  }

  // ---- step 2: details --------------------------------------------------
  Widget _detailsStep(Strings s) {
    String? err(String k, String key) => _invalid.contains(k) ? s[key] : null;
    final cat = _categories.where((c) => c.id == _category).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(s['wizMainInfo']),
        TextField(
          key: const Key('svc-title'),
          controller: _title,
          maxLength: 120,
          decoration: InputDecoration(
            labelText: s['wizNameLabel'],
            errorText: err('title', 'svcRequired'),
          ),
        ),
        const SizedBox(height: ZSpace.xs),
        TextField(
          key: const Key('svc-summary'),
          controller: _summary,
          maxLength: 500,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: s['wizDescLabel'],
            errorText: err('summary', 'svcRequired'),
          ),
        ),
        const SizedBox(height: ZSpace.md),
        _heading(s['wizParams']),
        TextField(
          key: const Key('svc-master'),
          controller: _master,
          maxLength: 120,
          decoration: InputDecoration(
            labelText: s['svcMaster'],
            errorText: err('master', 'svcRequired'),
          ),
        ),
        const SizedBox(height: ZSpace.xs),
        DropdownButtonFormField<int>(
          key: const Key('svc-slot'),
          initialValue: _slot,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: s['wizDuration'],
            prefixIcon: const Icon(Icons.schedule),
          ),
          items: [
            for (final m in slotChoices)
              DropdownMenuItem(value: m, child: Text('$m ${s['svcMinutes']}')),
          ],
          onChanged: (v) => setState(() => _slot = v ?? _slot),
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
        if (cat != null) ...[
          const SizedBox(height: ZSpace.md),
          _infoBox('${s['svcCategory']}: ${cat.title(s.lang)}'),
        ],
      ],
    );
  }

  // ---- step 3: price ----------------------------------------------------
  Widget _priceStep(Strings s) {
    final z = ZangarColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(s['wizCostTitle']),
        DecoratedBox(
          decoration: BoxDecoration(
            color: z.primaryContainer,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: z.primary, width: 1.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(ZSpace.sm + 2),
            child: Row(
              children: [
                Icon(Icons.radio_button_checked, color: z.primary),
                const SizedBox(width: ZSpace.sm),
                Expanded(
                  child: Text(
                    s['wizFixedPrice'],
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: ZSpace.md),
        TextField(
          key: const Key('svc-price'),
          controller: _price,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: s['wizFixedPriceHint'],
            suffixText: '₸',
            errorText: _invalid.contains('price') ? s['svcPriceInvalid'] : null,
          ),
        ),
        const SizedBox(height: ZSpace.md),
        _infoBox(s['wizPriceInfo']),
      ],
    );
  }

  // ---- step 4: photos ---------------------------------------------------
  Widget _photoStep(Strings s) {
    final z = ZangarColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(s['wizPhotosTitle']),
        Text(
          s['wizPhotosLead'],
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: z.muted),
        ),
        const SizedBox(height: ZSpace.md),
        InkWell(
          key: const Key('wiz-photo-add'),
          borderRadius: BorderRadius.circular(18),
          onTap: _photos.length >= maxPhotos ? null : _addPhoto,
          child: CustomPaint(
            painter: _DashedBorderPainter(
              color: z.primary.withValues(alpha: .6),
              radius: 18,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: ZSpace.lg,
                horizontal: ZSpace.md,
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.add_photo_alternate_outlined,
                    size: 40,
                    color: z.primary,
                  ),
                  const SizedBox(height: ZSpace.xs),
                  Text(
                    s['svcPhotosAdd'],
                    style: TextStyle(
                      color: z.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    s['wizPhotosAddHint'],
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    s['wizPhotosSpec'],
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: z.muted),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_photoError != null) ...[
          const SizedBox(height: ZSpace.sm),
          Text(
            _photoError!,
            key: const Key('svc-photos-error'),
            style: TextStyle(color: z.danger, fontWeight: FontWeight.w600),
          ),
        ],
        if (_photos.isNotEmpty) ...[
          const SizedBox(height: ZSpace.md),
          Text(
            '${s['wizPhotosUploaded'].replaceAll('{n}', '${_photos.length}')} / $maxPhotos',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: ZSpace.sm),
          Wrap(
            spacing: ZSpace.sm,
            runSpacing: ZSpace.sm,
            children: [
              for (var i = 0; i < _photos.length; i++) _photoTile(i, s),
            ],
          ),
        ],
        const SizedBox(height: ZSpace.md),
        _infoBox(s['wizPhotosNote']),
      ],
    );
  }

  Widget _photoTile(int i, Strings s) => Stack(
    key: Key('wiz-photo-$i'),
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.memory(
          _photos[i].bytes,
          width: 96,
          height: 96,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const SizedBox(
            width: 96,
            height: 96,
            child: Icon(Icons.image_outlined),
          ),
        ),
      ),
      if (i == 0)
        Positioned(
          left: 6,
          bottom: 6,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: ZangarColors.of(context).primary,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Text(
                '1',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      Positioned(
        right: 2,
        top: 2,
        child: InkWell(
          key: Key('wiz-photo-remove-$i'),
          onTap: () => setState(() => _photos.removeAt(i)),
          child: Tooltip(
            message: s['svcPhotosRemove'],
            child: const CircleAvatar(
              radius: 12,
              backgroundColor: Colors.white,
              child: Icon(Icons.close, size: 16),
            ),
          ),
        ),
      ),
    ],
  );

  // ---- step 5: review ---------------------------------------------------
  Widget _reviewStep(Strings s) {
    final z = ZangarColors.of(context);
    final cat = _categories.where((c) => c.id == _category).firstOrNull;
    final rows = <(String, IconData, String, String, int)>[
      (
        'category',
        Icons.layers_outlined,
        s['wizSCategory'],
        cat?.title(s.lang) ?? s['wizNone'],
        0,
      ),
      ('title', Icons.work_outline, s['wizNameLabel'], _title.text.trim(), 1),
      ('summary', Icons.notes, s['wizDescLabel'], _summary.text.trim(), 1),
      (
        'price',
        Icons.payments_outlined,
        s['wizSPrice'],
        '${s['svcFrom']} ${formatPrice(int.tryParse(_price.text.trim()) ?? 0)}',
        2,
      ),
      (
        'slot',
        Icons.schedule,
        s['wizDuration'],
        '$_slot ${s['svcMinutes']}',
        1,
      ),
      (
        'hours',
        Icons.access_time,
        s['wizWorkHours'],
        '${_start.text.trim()}–${_end.text.trim()}',
        1,
      ),
      ('master', Icons.person_outline, s['svcMaster'], _master.text.trim(), 1),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(s['wizReviewTitle']),
        Text(
          s['wizReviewLead'],
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: z.muted),
        ),
        const SizedBox(height: ZSpace.md),
        _card(
          Column(
            children: [
              for (final (key, icon, label, value, step) in rows)
                Padding(
                  key: Key('wiz-review-$key'),
                  padding: const EdgeInsets.symmetric(vertical: ZSpace.xs + 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icon, color: z.primary, size: 22),
                      const SizedBox(width: ZSpace.sm + 2),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: z.muted),
                            ),
                            Text(
                              value.isEmpty ? s['wizNone'] : value,
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        key: Key('wiz-edit-$key'),
                        tooltip: s['wizEditRow'],
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() => _step = step),
                        icon: Icon(
                          Icons.edit_outlined,
                          color: z.muted,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
              Padding(
                key: const Key('wiz-review-photos'),
                padding: const EdgeInsets.symmetric(vertical: ZSpace.xs + 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.image_outlined, color: z.primary, size: 22),
                    const SizedBox(width: ZSpace.sm + 2),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s['wizPhotosCount'].replaceAll(
                              '{n}',
                              '${_photos.length}',
                            ),
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: z.muted),
                          ),
                          if (_photos.isNotEmpty) ...[
                            const SizedBox(height: ZSpace.xs),
                            Wrap(
                              spacing: ZSpace.xs,
                              runSpacing: ZSpace.xs,
                              children: [
                                for (final p in _photos.take(4))
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.memory(
                                      p.bytes,
                                      width: 56,
                                      height: 56,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) =>
                                          const SizedBox(width: 56, height: 56),
                                    ),
                                  ),
                              ],
                            ),
                          ] else
                            Text(
                              s['wizNone'],
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: const Key('wiz-edit-photos'),
                      tooltip: s['wizEditRow'],
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _step = 3),
                      icon: Icon(Icons.edit_outlined, color: z.muted, size: 20),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: ZSpace.md),
        _infoBox(s['wizAfterPublish']),
      ],
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.step, required this.labels});
  final int step;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return DecoratedBox(
      key: const Key('wiz-stepper'),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F2A0C8C),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Row(
            children: [
              for (var i = 0; i < labels.length; i++)
                Expanded(
                  child: Semantics(
                    label: labels[i],
                    selected: i == step,
                    child: Column(
                      key: Key('wiz-step-$i'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                height: 2,
                                color: i == 0
                                    ? Colors.transparent
                                    : (i <= step
                                          ? z.primary
                                          : const Color(0xFFD9D4EA)),
                              ),
                            ),
                            _dot(i, z),
                            Expanded(
                              child: Container(
                                height: 2,
                                color: i == labels.length - 1
                                    ? Colors.transparent
                                    : (i < step
                                          ? z.primary
                                          : const Color(0xFFD9D4EA)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          labels[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: i == step
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: i == step
                                ? z.primary
                                : const Color(0xFF3A3A5C),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dot(int i, ZangarColors z) {
    final done = i < step;
    final active = i == step;
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? z.primary : Colors.white,
        border: Border.all(
          color: (done || active) ? z.primary : const Color(0xFFC9C3E0),
          width: active ? 4.5 : 2,
        ),
      ),
      child: done
          ? const Icon(Icons.check, size: 11, color: Colors.white)
          : null,
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color, required this.radius});
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 12) {
        canvas.drawPath(m.extractPath(d, (d + 7).clamp(0, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) => old.color != color;
}
