import 'package:zangar_device/zangar_device.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../config.dart';
import '../../home/home_models.dart' show homePeriodValid;
import '../../marketing/banners_api.dart';
import '../../marketing/ops/options_api.dart';
import '../home/publication_window.dart';
import '../localization/loc.dart';
import 'ops/option_field.dart';
import '../strings.dart';

/// Create/edit form of one Home banner (slot 084), hosted by a full-page route.
class BannerForm extends StatefulWidget {
  const BannerForm({super.key, required this.api, this.banner, this.pickImage, this.options});

  /// Catalog choices for cities and the action target; without them both are typed as before.
  final OptionsApi? options;
  final Future<XFile?> Function()? pickImage;
  final BannersApi api;
  final ControlBanner? banner;

  @override
  State<BannerForm> createState() => BannerFormState();
}

class BannerFormState extends State<BannerForm> {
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
  late DateTime? _from = widget.banner?.startsAt;
  late DateTime? _to = widget.banner?.endsAt;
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
      _order != null && _validCities && _validTarget && homePeriodValid(_from, _to) &&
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
    setState(() => _busy = true);
    try {
      final picked = await (widget.pickImage?.call() ??
          DevicePicker('banner.${banner.id}').pickImage(source: ImageSource.gallery, requestFullMetadata: false));
      if (picked == null || !mounted) return;
      const maxBytes = 2097152;
      final contentType = _mimeFor(picked);
      if (contentType == null || await picked.length() > maxBytes) {
        throw const FormatException();
      }
      if (!mounted) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty || bytes.length > maxBytes) throw const FormatException();
      final ticket = await widget.api.requestBannerImage(banner.id, contentType: contentType, sizeBytes: bytes.length);
      await widget.api.putBannerImageBytes(ticket.uploadUrl, bytes, contentType);
      await widget.api.confirmBannerImage(banner.id, contentType: contentType, sizeBytes: bytes.length, revision: ticket.revision);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['mktImageDone'])));
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['dirActionFailed'])));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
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
        startsAt: _from,
        endsAt: _to,
        campaignId: widget.banner?.campaignId,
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

  List<String> get _cityList => [for (final v in _cities.text.split(',')) if (v.trim().isNotEmpty) v.trim()];

  Widget _cityPicker(Strings s, OptionsApi options) => Padding(
        padding: const EdgeInsets.only(bottom: ZSpace.sm),
        child: OptionField(
          fieldKey: 'mkt-f-cities',
          label: s['mktCitiesF'],
          load: () => options.cities(Loc.of(context).lang),
          selected: _cityList,
          onChanged: (v) => setState(() => _cities.text = v.join(',')),
        ),
      );

  Widget _targetPicker(Strings s, OptionsApi options) => Padding(
        padding: const EdgeInsets.only(bottom: ZSpace.sm),
        child: OptionField(
          key: ValueKey('mkt-target-$_actionType-${_target.text}'),
          fieldKey: 'mkt-f-target',
          label: s['mktActionTarget'],
          multi: false,
          required: true,
          load: _actionType == 'category'
              ? () => options.categories(Loc.of(context).lang)
              : () => options.services(_cityList.firstOrNull ?? AppConfig.defaultCity),
          selected: _target.text.isEmpty ? const [] : [_target.text],
          onChanged: (v) => setState(() => _target.text = v.firstOrNull ?? ''),
        ),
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
                    onSelected: (_) => setState(() {
                      // A category id is not a service id.
                      if (widget.options != null && type != _actionType) _target.clear();
                      _actionType = type;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: ZSpace.sm),
            if (_actionType != 'catalog')
              widget.options == null ? _field('mkt-f-target', _target, s['mktActionTarget']) : _targetPicker(s, widget.options!),
            _field('mkt-f-sort', _sort, s['mktSort']),
            widget.options == null ? _field('mkt-f-cities', _cities, s['mktCitiesF']) : _cityPicker(s, widget.options!),
            SwitchListTile(
              key: const Key('mkt-f-active'),
              contentPadding: EdgeInsets.zero,
              title: Text(s['mktActiveSt']),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
            PublicationWindow(
              keyPrefix: 'mkt-window',
              startsAt: _from,
              endsAt: _to,
              onChanged: (from, to) => setState(() {
                _from = from;
                _to = to;
              }),
            ),
            const SizedBox(height: ZSpace.sm),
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
