import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'biz_chrome.dart';
import 'service_photos.dart';
import 'strings.dart';

import 'service_wizard_layout.dart';
import 'service_category_step.dart';
import 'service_city_card.dart';
import 'service_details_step.dart';
import 'service_price_step.dart';
import 'service_extras_card.dart';
import 'service_photo_step.dart';
import 'service_review_step.dart';

final _hhmmRe = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

/// Five-step "add a service" wizard (refs 34-38): category, details, price, photos, review.
/// Every field maps to the existing `POST /partner/services` contract; photos are picked locally
/// and uploaded through the gallery endpoints right after the service exists.
class ServiceWizardScreen extends StatefulWidget {
  const ServiceWizardScreen({super.key, required this.api, this.initialCategory, this.photoPicker, this.photoUploader});
  final ServicesApi api;
  final String? initialCategory;
  final ServicePhotoPicker? photoPicker;
  final ServicePhotoUploader? photoUploader;

  @override
  State<ServiceWizardScreen> createState() => _ServiceWizardScreenState();
}

class _ServiceWizardScreenState extends State<ServiceWizardScreen> {
  static const maxPhotos = 10;
  final _title = TextEditingController();
  final _summary = TextEditingController();
  final _price = TextEditingController();
  final _master = TextEditingController();
  final _included = TextEditingController();
  final _start = TextEditingController(text: '09:00');
  final _end = TextEditingController(text: '20:00');
  final _search = TextEditingController();
  final _visit = TextEditingController();
  ServiceType _type = ServiceType.home;
  List<ServiceAddon> _addons = const [];
  int _slot = 60;
  int _step = 0;
  String? _category;
  List<ServiceCategory> _categories = const [];
  bool _categoriesLoaded = false;

  /// True once the company profile gave no usable city, so the owner has to pick one.
  bool _askCity = false;
  CityOption? _city;
  final _photos = <PickedServicePhoto>[];
  bool _sending = false;
  String? _error;
  String? _photoError;
  Set<String> _invalid = {};
  late final ServicePhotoPicker _picker = widget.photoPicker ?? SystemServicePhotoPicker();
  late final ServicePhotoUploader _uploader = widget.photoUploader ?? HttpServicePhotoUploader();

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory;
    widget.api.listingCity().then((slug) {
      if (mounted && slug == null) setState(() => _askCity = true);
    });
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
    for (final c in [_title, _summary, _price, _master, _included, _start, _end, _search, _visit]) {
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
        final missing = _categories.isNotEmpty && !_categories.any((c) => c.id == _category);
        if (missing) bad.add('category');
      case 1:
        if (_title.text.trim().isEmpty) bad.add('title');
        if (_summary.text.trim().isEmpty) bad.add('summary');
        if (_master.text.trim().isEmpty) bad.add('master');
        if (_askCity && _city == null) bad.add('city');
        if (!_hhmmRe.hasMatch(_start.text.trim())) bad.add('start');
        if (!_hhmmRe.hasMatch(_end.text.trim())) bad.add('end');
        final lines = _includedLines;
        if (lines.length > 12 || lines.any((l) => l.length > 120)) {
          bad.add('included');
        }
      case 2:
        final price = int.tryParse(_price.text.trim());
        if (price == null || price < 0 || price > 100000000) bad.add('price');
        if (parseVisitFee(_visit.text) == null) bad.add('visit');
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
          serviceType: _type,
          visitFee: parseVisitFee(_visit.text) ?? 0,
          city: _askCity ? _city?.slug : null,
        ),
      );
      if (_addons.isNotEmpty) {
        try {
          await widget.api.replaceAddons(created.id, _addons);
        } catch (_) {
          messenger.showSnackBar(SnackBar(content: Text(s['svcAddonsFailed'])));
        }
      }
      var failed = 0;
      for (final photo in _photos) {
        try {
          final reserved = await widget.api.requestGalleryUpload(
            created.id,
            contentType: photo.contentType,
            sizeBytes: photo.bytes.length,
          );
          await _uploader.put(reserved.uploadUrl, photo.bytes, photo.contentType);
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
      final city = e.cityRequired || e.invalidCity;
      setState(() {
        _sending = false;
        _error = e.invalidHours
            ? s['svcInvalidHours']
            : e.invalidCity
            ? s['svcCityRejected']
            : e.cityRequired
            ? s['svcCityRequired']
            : s['svcSaveFailed'];
        if (city) {
          _askCity = true;
          _city = null;
        }
        if (e.invalidHours || city) _step = 1;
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
                    bottom: ServiceStepper(
                      step: _step,
                      labels: [s['wizSCategory'], s['wizSDetails'], s['wizSPrice'], s['wizSPhoto'], s['wizSReview']],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(ZSpace.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        switch (_step) {
                          0 => ServiceCategoryStep(
                            search: _search,
                            categories: _categories,
                            categoriesLoaded: _categoriesLoaded,
                            category: _category,
                            invalid: _invalid,
                            onSearch: () => setState(() {}),
                            onSelect: (id) => setState(() {
                              _category = id;
                              _invalid = {};
                            }),
                          ),
                          1 => ServiceDetailsStep(
                              title: _title,
                              summary: _summary,
                              master: _master,
                              included: _included,
                              start: _start,
                              end: _end,
                              slot: _slot,
                              categories: _categories,
                              category: _category,
                              invalid: _invalid,
                              onSlot: (v) => setState(() => _slot = v ?? _slot),
                              type: _type,
                              onType: (t) => setState(() => _type = t),
                              cityCard: _askCity
                                  ? ServiceCityCard(
                                      api: widget.api,
                                      selected: _city,
                                      invalid: _invalid.contains('city'),
                                      onSelected: (c) => setState(() {
                                        _city = c;
                                        _invalid = {..._invalid}..remove('city');
                                      }),
                                    )
                                  : null,
                          ),
                          2 => Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              wizardCard(context, ServicePriceStep(price: _price, invalid: _invalid)),
                              const SizedBox(height: ZSpace.md),
                              wizardCard(
                                context,
                                ServiceExtrasCard(
                                  visitFee: _visit,
                                  visitInvalid: _invalid.contains('visit'),
                                  addons: _addons,
                                  onAddons: (a) => setState(() => _addons = a),
                                ),
                              ),
                            ],
                          ),
                          3 => wizardCard(
                            context,
                            ServicePhotoStep(
                              photos: _photos,
                              photoError: _photoError,
                              maxPhotos: maxPhotos,
                              onAdd: _addPhoto,
                              onRemove: (i) => setState(() => _photos.removeAt(i)),
                            ),
                          ),
                          _ => ServiceReviewStep(
                            categories: _categories,
                            category: _category,
                            title: _title.text,
                            summary: _summary.text,
                            price: _price.text,
                            slot: _slot,
                            start: _start.text,
                            end: _end.text,
                            master: _master.text,
                            photos: _photos,
                            onEdit: (step) => setState(() => _step = step),
                            type: _type,
                            visitFee: parseVisitFee(_visit.text) ?? 0,
                            addons: _addons,
                            city: _askCity ? _city?.name : null,
                          ),
                        },
                        if (_error != null) ...[
                          const SizedBox(height: ZSpace.md),
                          Text(
                            _error!,
                            key: const Key('svc-error'),
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: ZangarColors.of(context).danger, fontWeight: FontWeight.w600),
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
                padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.sm),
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
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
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
}
