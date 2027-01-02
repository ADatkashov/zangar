import 'package:zangar_device/zangar_device.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../config.dart';
import '../../home/home_models.dart' show homePeriodValid;
import '../../marketing/banners_api.dart';
import '../../marketing/ops/options_api.dart';
import '../../shell/shell_layout.dart';
import '../catalog/catalog_v31.dart' show V31Labelled;
import '../finance_v31.dart';
import '../home/publication_window.dart';
import '../settings/v31_parts.dart' show V31Segments;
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
  String _lang = 'ru';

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

  bool get _validCities => _cities.text.trim().isEmpty || _cities.text.split(',').every((v) => RegExp(r'^[a-z][a-z-]{1,39}$').hasMatch(v.trim()));

  bool get _validTarget => _actionType == 'catalog' || RegExp(r'^[a-fA-F0-9]{8}-(?:[a-fA-F0-9]{4}-){3}[a-fA-F0-9]{12}$').hasMatch(_target.text.trim());

  bool get _valid =>
      _order != null &&
      _validCities &&
      _validTarget &&
      homePeriodValid(_from, _to) &&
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
      final picked = await (widget.pickImage?.call() ?? DevicePicker('banner.${banner.id}').pickImage(source: ImageSource.gallery, requestFullMetadata: false));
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
      await widget.api.saveBanner(
        ControlBanner(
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
        ),
      );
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

  /// The three text fields of the language picked in the switch.
  Widget _texts(Strings s) {
    final (title, sub, cta) = switch (_lang) {
      'kk' => (_titleKk, _subKk, _ctaKk),
      'en' => (_titleEn, _subEn, _ctaEn),
      _ => (_titleRu, _subRu, _ctaRu),
    };
    final missing = [
      for (final (code, t, c) in [('RU', _titleRu, _ctaRu), ('KK', _titleKk, _ctaKk), ('EN', _titleEn, _ctaEn)])
        if (t.text.trim().isEmpty || c.text.trim().isEmpty) code,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 220),
            child: V31Segments<String>(
              segments: const [('ru', 'RU', Key('mkt-lang-ru')), ('kk', 'KK', Key('mkt-lang-kk')), ('en', 'EN', Key('mkt-lang-en'))],
              selected: _lang,
              onSelected: (v) => setState(() => _lang = v),
            ),
          ),
        ),
        const SizedBox(height: ZSpace.sm),
        // Hidden languages still block saving, so name the ones that are not filled in.
        if (widget.banner != null && missing.isNotEmpty || missing.isNotEmpty && missing.length < 3)
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.xs),
            child: Text('${s['mktLangMissing']}: ${missing.join(', ')}', key: const Key('mkt-f-langs'), style: Theme.of(context).textTheme.bodySmall),
          ),
        V31Labelled(s['bannerTitle'], child: _field('mkt-f-title-$_lang', title)),
        V31Labelled(s['mktSubtitleF'], child: _field('mkt-f-sub-$_lang', sub)),
        V31Labelled(s['mktCta'], child: _field('mkt-f-cta-$_lang', cta)),
      ],
    );
  }

  Widget _action(Strings s) {
    final type = V31Labelled(
      s['mktActionType'],
      child: DropdownButtonFormField<String>(
        key: const Key('mkt-action'),
        initialValue: _actionType,
        isExpanded: true,
        decoration: const InputDecoration(isDense: true),
        items: [
          for (final value in ['catalog', 'category', 'service'])
            DropdownMenuItem(
              value: value,
              child: Text(
                s[switch (value) {
                  'category' => 'mktActionCategory',
                  'service' => 'mktActionService',
                  _ => 'mktActionCatalog',
                }],
                key: Key('mkt-action-$value'),
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: (value) => setState(() {
          if (value == null) return;
          // A category id is not a service id.
          if (widget.options != null && value != _actionType) _target.clear();
          _actionType = value;
        }),
      ),
    );
    if (_actionType == 'catalog') return type;
    final target = widget.options == null ? V31Labelled(s['mktActionTarget'], child: _field('mkt-f-target', _target)) : _targetPicker(s, widget.options!);
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth >= 420
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: type),
                const SizedBox(width: ZSpace.sm),
                Expanded(child: target),
              ],
            )
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [type, target]),
    );
  }

  List<String> get _cityList => [
    for (final v in _cities.text.split(','))
      if (v.trim().isNotEmpty) v.trim(),
  ];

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
      load: _actionType == 'category' ? () => options.categories(Loc.of(context).lang) : () => options.services(_cityList.firstOrNull ?? AppConfig.defaultCity),
      selected: _target.text.isEmpty ? const [] : [_target.text],
      onChanged: (v) => setState(() => _target.text = v.firstOrNull ?? ''),
    ),
  );

  Widget _field(String key, TextEditingController c) {
    final s = Strings.of(context);
    final error = c == _sort && _order == null
        ? s['wholeNumber']
        : c == _cities && !_validCities
        ? s['cityCodes']
        : c == _target && !_validTarget
        ? s['mktActionTarget']
        : null;
    return TextField(
      key: Key(key),
      controller: c,
      // dart format off
      maxLength: key.startsWith('mkt-f-cta-') ? 40 : key.startsWith('mkt-f-title-') ? 120 : c == _cities ? null : 240,
      // dart format on
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(isDense: true, counterText: '', errorText: error, errorMaxLines: 3),
    );
  }

  Widget _showing(Strings s) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (widget.options == null) V31Labelled(s['mktCitiesF'], child: _field('mkt-f-cities', _cities)) else _cityPicker(s, widget.options!),
      V31Labelled(s['mktSort'], child: _field('mkt-f-sort', _sort)),
      SwitchListTile(
        key: const Key('mkt-f-active'),
        contentPadding: EdgeInsets.zero,
        title: Text(s['mktActiveSt']),
        value: _active,
        onChanged: (v) => setState(() => _active = v),
      ),
      // The frame draws no schedule; a banner that already has one keeps it visible, or it could not be lifted.
      if (widget.banner?.startsAt != null || widget.banner?.endsAt != null)
        PublicationWindow(
          keyPrefix: 'mkt-window',
          startsAt: _from,
          endsAt: _to,
          onChanged: (from, to) => setState(() {
            _from = from;
            _to = to;
          }),
        ),
      const SizedBox(height: ZSpace.xs),
      Text(s['mktImageNote'], style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
      if (widget.banner != null) ...[
        const SizedBox(height: ZSpace.sm),
        OutlinedButton.icon(
          key: const Key('mkt-image-btn'),
          onPressed: _busy ? null : _uploadImage,
          icon: const Icon(Icons.file_upload_outlined),
          label: Text(s['mktUploadImage']),
        ),
      ],
      if (_error)
        Text(
          s['dirActionFailed'],
          key: const Key('mkt-f-error'),
          style: TextStyle(color: ZangarColors.of(context).danger),
        ),
      const SizedBox(height: ZSpace.sm),
      FilledButton(key: const Key('mkt-save'), onPressed: _valid && !_busy ? _save : null, child: Text(s['save'])),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final texts = V31Card(
      title: s['mktTexts'],
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _texts(s),
            Text(s['mktAction'], style: t.titleSmall),
            const SizedBox(height: ZSpace.xs),
            _action(s),
          ],
        ),
      ),
    );
    final showing = V31Card(
      title: s['mktShowing'],
      child: Material(type: MaterialType.transparency, child: _showing(s)),
    );
    // 127:250338: the desktop top bar carries the heading.
    final inShell = ShellTitle.above(context);
    final side = inShell ? ZSpace.lg : ZSpace.md;
    return V31Surface(
      child: Padding(
        padding: EdgeInsets.fromLTRB(side, inShell ? ZSpace.lg : 0, side, MediaQuery.viewInsetsOf(context).bottom + ZSpace.md),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!inShell) ...[Text(widget.banner == null ? s['mktCreate'] : s['mktEdit'], style: t.titleLarge), const SizedBox(height: ZSpace.sm)],
              LayoutBuilder(
                builder: (context, box) => box.maxWidth >= 700
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: texts),
                          const SizedBox(width: ZSpace.md),
                          SizedBox(width: box.maxWidth >= 1000 ? 440 : 300, child: showing),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          texts,
                          const SizedBox(height: ZSpace.sm),
                          showing,
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
