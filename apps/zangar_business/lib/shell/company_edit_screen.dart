import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../onboarding/onboarding_api.dart';
import '../ui/service_photos.dart';
import '../ui/v31_company_kit.dart';
import '../ui/v31_work_theme.dart';
import '../ui/strings.dart';
import 'company_profile.dart';
import '../ui/unsaved_changes_guard.dart';

/// Edits the approved company's editable profile (`PUT /partner/profile`), composed as BZ-V3-131.
/// The frame has no description field: the server requires it, so the stored value is sent back unchanged.
/// Legal identity fields (official name, registration number, sector) are server-owned
/// and are never sent from here; the server stays the validator and answers 422/400
/// for anything it rejects, which this screen shows instead of guessing locally.
class CompanyEditScreen extends StatefulWidget {
  const CompanyEditScreen({super.key, required this.api, required this.initial, this.onLogoChanged, this.logoPicker, this.logoUploader});
  final OnboardingApi api;
  final CompanyProfile initial;

  /// The logo is saved as soon as it is picked, without «Сохранить изменения».
  final VoidCallback? onLogoChanged;
  final ServicePhotoPicker? logoPicker;
  final ServicePhotoUploader? logoUploader;

  @override
  State<CompanyEditScreen> createState() => _CompanyEditScreenState();
}

class _CompanyEditScreenState extends State<CompanyEditScreen> {
  late final _tradeName = TextEditingController(text: widget.initial.tradeName ?? '');
  late final _address = TextEditingController(text: widget.initial.address ?? '');
  late final _phone = TextEditingController(text: widget.initial.phone ?? '');
  late final _whatsapp = TextEditingController(text: widget.initial.whatsapp ?? '');
  String? _city;
  List<(String slug, String label)>? _cities;
  bool _busy = false;
  bool _logoBusy = false;
  late bool? _hasLogo = widget.initial.hasLogo;
  String? _error;

  /// A 21 px line in a 56 px field, as V3/Input draws it.
  static const _padding = EdgeInsets.symmetric(horizontal: 16, vertical: 17.5);

  static final _phoneRe = RegExp(r'^\+[1-9][0-9]{7,14}$');

  bool _citiesRequested = false;

  @override
  void initState() {
    super.initState();
    _city = widget.initial.citySlug;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_citiesRequested) {
      _citiesRequested = true;
      _loadCities();
    }
  }

  @override
  void dispose() {
    _tradeName.dispose();
    _address.dispose();
    _phone.dispose();
    _whatsapp.dispose();
    super.dispose();
  }

  Future<void> _loadCities() async {
    final lang = Strings.of(context).lang;
    try {
      final setup = await widget.api.setup();
      final cities = <(String, String)>[
        for (final item in (setup['cities'] as List?) ?? const [])
          if (item is Map && item['slug'] is String)
            (
              item['slug'] as String,
              (item[switch (lang) { 'kk' => 'nameKk', 'en' => 'nameEn', _ => 'nameRu' }] as String?) ?? item['slug'] as String,
            ),
      ];
      if (!mounted) return;
      setState(() => _cities = cities);
    } catch (_) {
      if (mounted) setState(() => _cities = const []); // falls back to a slug text field below
    }
  }

  bool _valid(Strings s) {
    final ok = _tradeName.text.trim().isNotEmpty &&
        _tradeName.text.trim().length <= 120 &&
        _address.text.trim().isNotEmpty &&
        _address.text.trim().length <= 240 &&
        (_city?.trim().isNotEmpty ?? false) &&
        _phoneRe.hasMatch(_phone.text.trim()) &&
        (_whatsapp.text.trim().isEmpty || _phoneRe.hasMatch(_whatsapp.text.trim()));
    if (!ok && mounted) setState(() => _error = s['companyEditInvalid']);
    return ok;
  }

  Future<void> _save() async {
    if (_busy) return;
    final s = Strings.of(context);
    if (!_valid(s)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.savePartnerProfile({
        'tradeName': _tradeName.text.trim(),
        'description': widget.initial.description ?? '',
        'city': _city!.trim(),
        'address': _address.text.trim(),
        'phone': _phone.text.trim(),
        'whatsapp': _whatsapp.text.trim().isEmpty ? null : _whatsapp.text.trim(),
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = s['companySaveFailed'];
        });
      }
    }
  }

  Future<void> _replaceLogo(Strings s) async {
    if (_logoBusy) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _logoBusy = true;
      _error = null;
    });
    String? failure;
    try {
      final photo = await (widget.logoPicker ?? SystemServicePhotoPicker('company-logo')).pick();
      if (photo == null) return;
      final type = sniffGalleryImageType(photo.bytes);
      final size = photo.bytes.length;
      if (type == null || size > maxGalleryPhotoBytes) {
        failure = 'companyLogoInvalid';
        return;
      }
      final reserved = await widget.api.reserveCompanyLogo(type, size);
      await (widget.logoUploader ?? HttpServicePhotoUploader()).put(reserved['uploadUrl'] as String, photo.bytes, type);
      await widget.api.confirmCompanyLogo(type, size, reserved['revision'] as String);
      _hasLogo = true;
      widget.onLogoChanged?.call();
      messenger.showSnackBar(SnackBar(content: Text(s['companyLogoSaved'])));
    } on OnboardingException catch (e) {
      failure = e.code == 'storage_not_configured' ? 'companyLogoUnavailable' : 'companyLogoFailed';
    } catch (_) {
      failure = 'companyLogoFailed';
    } finally {
      if (mounted) {
        setState(() {
          _logoBusy = false;
          if (failure != null) _error = s[failure];
        });
      }
    }
  }

  Future<void> _pickCity(Strings s) async {
    final picked = await showV31Sheet<String>(
      context,
      Builder(
        builder: (sheet) => V31SheetBody(
          title: s['companyCity'],
          closeLabel: s['close'],
          children: [
            const SizedBox(height: 8),
            for (final (slug, label) in _cities!)
              ZV31ListRow(key: Key('company-city-$slug'), title: label, trailing: slug == _city ? '✓' : null, onTap: () => Navigator.of(sheet).pop(slug)),
          ],
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _city = picked);
  }

  /// A labelled V3.1 input block; the blocks are 12 apart.
  Widget _block(ZV31 z, String label, Widget field) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
      const SizedBox(height: 8),
      field,
    ],
  );

  Widget _field(ZV31 z, String label, Key key, TextEditingController controller, {int? maxLength, TextInputType? keyboard}) => _block(
    z,
    label,
    TextField(
      key: key,
      controller: controller,
      maxLength: maxLength,
      keyboardType: keyboard,
      style: ZV31Text.bodyStrong,
      decoration: const InputDecoration(counterText: '', contentPadding: _padding),
    ),
  );

  @override
  Widget build(BuildContext context) => V31WorkTheme(child: Builder(builder: _form));

  Widget _form(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final cityLabel = _cities?.where((c) => c.$1 == _city).firstOrNull?.$2 ?? _city;
    return UnsavedChangesGuard(
      controllers: [_tradeName, _address, _phone, _whatsapp],
      extraDirty: _city != widget.initial.citySlug,
      child: V31Page(
        title: s['companyEditTitle'],
        backLabel: s['back'],
        footer: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_error != null) ...[
            Text(_error!, key: const Key('company-edit-error'), style: ZV31Text.bodyStrong.copyWith(color: z.dangerFg)),
            const SizedBox(height: 8),
          ],
          FilledButton(key: const Key('company-save'), onPressed: _busy || _logoBusy ? null : _save, child: Text(s['companySaveChanges'], textAlign: TextAlign.center)),
        ]),
        body: ListView(padding: const EdgeInsets.symmetric(horizontal: v31Gutter, vertical: 8), children: [
          _field(z, s['companyNameForClients'], const Key('company-trade-name'), _tradeName, maxLength: 120),
          // The activity type is the server-owned sector: shown, never edited or sent.
          const SizedBox(height: 12),
          _block(
            z,
            s['companyActivity'],
            InputDecorator(
              key: const Key('company-sector'),
              decoration: const InputDecoration(contentPadding: _padding),
              child: Text(widget.initial.sector ?? '', style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
            ),
          ),
          const SizedBox(height: 12),
          _field(z, s['companyPhone'], const Key('company-phone'), _phone, keyboard: TextInputType.phone),
          const SizedBox(height: 12),
          _field(z, s['companyWhatsapp'], const Key('company-whatsapp'), _whatsapp, keyboard: TextInputType.phone),
          const SizedBox(height: 12),
          if (_cities != null && _cities!.isNotEmpty)
            ZV31ListRow(key: const Key('company-city'), title: s['companyCity'], subtitle: cityLabel, onTap: _busy ? null : () => _pickCity(s))
          else
            _block(z, s['companyCity'], TextFormField(key: const Key('company-city'), initialValue: _city ?? '', decoration: const InputDecoration(contentPadding: _padding), onChanged: (v) => setState(() => _city = v))),
          const SizedBox(height: 12),
          _field(z, s['address'], const Key('company-address'), _address, maxLength: 240),
          if (_hasLogo != null) ...[
            const SizedBox(height: 12),
            ZV31ListRow(
              key: const Key('company-logo'),
              icon: ZV31Glyph.camera,
              title: s['companyLogo'],
              subtitle: s[_logoBusy ? 'companyLogoUploading' : (_hasLogo! ? 'companyLogoReplace' : 'companyLogoAdd')],
              onTap: _busy || _logoBusy ? null : () => _replaceLogo(s),
            ),
          ],
        ]),
      ),
    );
  }
}
