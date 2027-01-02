import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/shell_layout.dart';
import '../ui/form_page.dart';
import '../ui/people_v31.dart';
import '../ui/strings.dart';
import 'beauty_cities.dart';
import 'beauty_kit.dart';

/// Registers a salon (`POST /control/partners`, the only way a salon appears), V3.1 127:247870. Pops `true` once
/// registered.
Future<bool?> openBeautySalonForm(BuildContext context, BeautyControlApi api, BeautyCities? cities) => pushFormPage(
      context,
      PeopleTheme(builder: (_) => _SalonForm(api: api, cities: cities)),
      shellTitle: Strings.of(context)['beautyRegister'],
    );

class _SalonForm extends StatefulWidget {
  const _SalonForm({required this.api, this.cities});
  final BeautyControlApi api;
  final BeautyCities? cities;

  @override
  State<_SalonForm> createState() => _SalonFormState();
}

class _SalonFormState extends State<_SalonForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();
  final _latitude = TextEditingController();
  final _longitude = TextEditingController();
  final _timezone = TextEditingController();
  final _member = TextEditingController();
  Map<String, String> _cities = const {};
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    cityNames(widget.cities, Strings.of(context).lang).then((names) {
      if (mounted) setState(() => _cities = names);
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _city, _address, _latitude, _longitude, _timezone, _member]) {
      c.dispose();
    }
    super.dispose();
  }

  static num? _number(String text) => num.tryParse(text.trim().replaceAll(',', '.'));
  static String? _optional(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final ok = await runBeauty(
      context,
      () => widget.api.createSalon(
        name: _name.text.trim(),
        city: _city.text.trim(),
        address: _optional(_address),
        latitude: _number(_latitude.text),
        longitude: _number(_longitude.text),
        timezone: _optional(_timezone),
        memberSubject: _member.text.trim(),
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).pop(true);
  }

  String? _required(String? v) => (v ?? '').trim().isEmpty ? Strings.of(context)['beautyRequired'] : null;

  /// Latitude and longitude come together and within [limit].
  String? _coordinate(String text, String other, double limit) {
    final error = Strings.of(context)['beautyErrLocation'];
    if (text.trim().isEmpty) return other.trim().isEmpty ? null : error;
    final n = _number(text);
    return n == null || n.abs() > limit ? error : null;
  }

  /// A labelled field of the frame: the label above, the note under it.
  Widget _labelled(String label, Widget field) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
          const SizedBox(height: 8),
          field,
        ],
      ),
    );
  }

  Widget _field(String id, TextEditingController c, String label,
          {String? Function(String?)? validator, int? max, String? helper, String? hint}) =>
      _labelled(
        label,
        TextFormField(
          key: Key('beauty-form-$id'),
          controller: c,
          maxLength: max,
          decoration: InputDecoration(helperText: helper, helperMaxLines: 3, hintText: hint, counterText: ''),
          validator: validator,
        ),
      );

  /// The directory's cities by name; typed as a code when the directory cannot be read.
  Widget _cityList(Strings s) => _labelled(
        s['beautyCity'],
        DropdownButtonFormField<String>(
          key: const Key('beauty-form-city'),
          isExpanded: true,
          items: [for (final e in _cities.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: (v) => _city.text = v ?? '',
          validator: (v) => v == null ? s['beautyRequired'] : null,
        ),
      );

  Widget _pair(bool stacked, Widget first, Widget second) => stacked
      ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [first, second])
      : Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Expanded(child: first), const SizedBox(width: 12), Expanded(child: second)],
        );

  Widget _fields(Strings s, bool stacked) {
    final z = ZV31.of(context);
    return PCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['beautySalonProfile'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
          const SizedBox(height: 16),
          _field('name', _name, s['beautyName'], validator: _required, max: 120),
          _pair(
            stacked,
            _cities.isEmpty ? _field('city', _city, s['beautyCitySlug'], validator: _required, max: 40) : _cityList(s),
            _field('address', _address, s['beautyAddress'], max: 240),
          ),
          _pair(
            stacked,
            _field('latitude', _latitude, s['beautyLatitude'], validator: (v) => _coordinate(v ?? '', _longitude.text, 90)),
            _field('longitude', _longitude, s['beautyLongitude'], validator: (v) => _coordinate(v ?? '', _latitude.text, 180)),
          ),
          _field('timezone', _timezone, s['beautyTimezone'], max: 64, hint: s['beautyTimezoneHelp'], helper: s['beautyTimezoneEmpty']),
          _field('member', _member, s['beautyOwner'], validator: _required, max: 128, helper: s['beautyOwnerHelp']),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 16,
            runSpacing: 8,
            children: [
              TextButton(
                key: const Key('beauty-form-cancel'),
                style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(120, 48))),
                onPressed: () => Navigator.of(context).maybePop(false),
                child: Text(s['cancel']),
              ),
              FilledButton(
                key: const Key('beauty-form-save'),
                style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(220, 48))),
                onPressed: _saving ? null : _save,
                child: Text(s['beautyRegister']),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Form(
      key: _form,
      child: LayoutBuilder(
        builder: (context, bounds) => SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Align(
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!ShellTitle.above(context)) ...[
                    Text(s['beautyRegister'], style: ZV31Text.title.copyWith(color: ZV31.of(context).ink)),
                    const SizedBox(height: 16),
                  ],
                  _fields(s, bounds.maxWidth < 600),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
