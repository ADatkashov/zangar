import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../catalog/catalog_api.dart';
import '../catalog/catalog_v31.dart';
import 'city_views.dart';
import '../people_v31.dart';
import '../strings.dart';

/// The form of one city: the side panel of frame 127:246827, or a full page on a narrow screen.
class CitySheet extends StatefulWidget {
  const CitySheet({super.key, required this.api, required this.city, this.panel = false, this.draft, this.onDraft, this.onSaved});
  final CatalogApi api;
  final CityAdminRow city;

  /// The desktop side panel instead of the full page.
  final bool panel;
  final Map<String, Object>? draft;
  final ValueChanged<Map<String, Object>?>? onDraft;
  final ValueChanged<String>? onSaved;

  /// A city without a code is a new one: the panel asks for the code and creates it.
  bool get creating => city.slug.isEmpty;

  @override
  State<CitySheet> createState() => _CitySheetState();
}

class _CitySheetState extends State<CitySheet> {
  late final Map<String, String> _stored = {
    if (widget.creating) 'slug': '',
    'ru': widget.city.nameRu,
    'kk': widget.city.nameKk,
    'en': widget.city.nameEn,
    'clat': widget.city.centerLat?.toString() ?? '',
    'clon': widget.city.centerLon?.toString() ?? '',
  };
  late final Map<String, TextEditingController> _fields = {
    for (final e in _stored.entries) e.key: TextEditingController(text: widget.draft?[e.key] as String? ?? e.value),
  };
  TextEditingController get _ru => _fields['ru']!;
  TextEditingController get _kk => _fields['kk']!;
  TextEditingController get _en => _fields['en']!;
  TextEditingController get _clat => _fields['clat']!;
  TextEditingController get _clon => _fields['clon']!;
  late bool _active = widget.draft?['active'] as bool? ?? widget.city.active;
  bool _busy = false;
  bool _error = false;

  void _changed() {
    setState(() {});
    final same = _active == widget.city.active && _fields.entries.every((e) => e.value.text == _stored[e.key]);
    widget.onDraft?.call(same ? null : {for (final e in _fields.entries) e.key: e.value.text, 'active': _active});
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  double? _num(TextEditingController c) {
    final raw = c.text.trim().replaceAll(',', '.');
    return raw.isEmpty ? null : double.tryParse(raw);
  }

  static final _code = RegExp(r'^[a-z][a-z-]{1,39}$');

  bool get _valid {
    if (widget.creating && !_code.hasMatch(_fields['slug']!.text.trim())) return false;
    if (_ru.text.trim().isEmpty || _kk.text.trim().isEmpty || _en.text.trim().isEmpty) return false;
    return _validCoordinates;
  }

  bool get _validCoordinates {
    for (final (c, bound) in [(_clat, 90), (_clon, 180)]) {
      if (c.text.trim().isEmpty) continue;
      final value = _num(c);
      if (value == null || !value.isFinite || value.abs() > bound) return false;
    }
    final clat = _num(_clat);
    final clon = _num(_clon);
    if ((clat == null) != (clon == null)) return false;
    final city = widget.city;
    if (city.hasBox && clat != null) {
      return clat >= city.south! && clat <= city.north! && clon! >= city.west! && clon <= city.east!;
    }
    return true;
  }

  Future<void> _save() async {
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _error = false;
    });
    try {
      final city = CityAdminRow(
        slug: widget.creating ? _fields['slug']!.text.trim() : widget.city.slug,
        nameRu: _ru.text,
        nameKk: _kk.text,
        nameEn: _en.text,
        active: _active,
        centerLat: _num(_clat),
        centerLon: _num(_clon),
        south: widget.city.south,
        west: widget.city.west,
        north: widget.city.north,
        east: widget.city.east,
      );
      await (widget.creating ? (widget.api as CityCreateApi).createCity(city) : widget.api.saveCity(city));
      if (!mounted) return;
      if (widget.onSaved == null) {
        Navigator.of(context).pop(true);
      } else {
        setState(() => _busy = false);
        widget.onSaved!(city.slug);
      }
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

  Widget _field(Color ink, String key, TextEditingController c, String label, {int max = 120}) => V31Labelled(
    label,
    child: TextField(
      key: Key(key),
      controller: c,
      maxLength: max,
      style: ZV31Text.bodyStrong.copyWith(color: ink),
      onChanged: (_) => _changed(),
      decoration: const InputDecoration(counterText: ''),
    ),
  );

  @override
  Widget build(BuildContext context) => PeopleTheme(builder: _form);

  Widget _form(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final names = [
      if (widget.creating) _field(z.ink, 'geo-f-slug', _fields['slug']!, catText(context, 'code'), max: 40),
      _field(z.ink, 'geo-f-name-ru', _ru, catText(context, 'nameRu')),
      _field(z.ink, 'geo-f-name-kk', _kk, catText(context, 'nameKk')),
      _field(z.ink, 'geo-f-name-en', _en, catText(context, 'nameEn')),
    ];
    Widget pair(Widget a, Widget b) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: a),
        const SizedBox(width: 12),
        Expanded(child: b),
      ],
    );
    final centreLat = _field(z.ink, 'geo-f-clat', _clat, catText(context, 'centreLat'));
    final centreLon = _field(z.ink, 'geo-f-clon', _clon, catText(context, 'centreLon'));
    final invalid = _validCoordinates
        ? null
        : Text(
            s['geoCentreInvalid'],
            key: const Key('geo-invalid'),
            style: ZV31Text.caption.copyWith(color: z.dangerFg),
          );
    final status = V31Toggle(
      label: catText(context, 'cityOpen'),
      value: _active,
      switchKey: const Key('geo-f-active'),
      onChanged: (v) {
        _active = v;
        _changed();
      },
    );
    final error = _error
        ? Text(
            s['dirActionFailed'],
            key: const Key('geo-f-error'),
            style: ZV31Text.body.copyWith(color: z.dangerFg),
          )
        : null;
    final save = FilledButton(
      key: const Key('geo-save'),
      style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
      onPressed: _valid && !_busy ? _save : null,
      child: Text(s['save']),
    );
    if (widget.panel) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(widget.creating ? catText(context, 'addCity') : widget.city.name(s.lang), style: ZV31Text.subtitle.copyWith(color: z.ink)),
                  const SizedBox(height: 12),
                  ...names,
                  centreLat,
                  centreLon,
                  status,
                  ?invalid,
                  ?error,
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          save,
        ],
      );
    }
    return CityFormPage(
      title: '${s['geoEdit']} · ${widget.city.slug}',
      name: widget.city.name(s.lang),
      names: names,
      status: status,
      coordinates: [pair(centreLat, centreLon), ?invalid],
      error: error,
      save: save,
      onCancel: _busy ? null : () => Navigator.of(context).pop(false),
    );
  }
}
