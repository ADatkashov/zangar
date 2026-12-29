import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/form_page.dart';
import '../ui/strings.dart';
import 'beauty_cities.dart';
import 'beauty_kit.dart';

/// Registers a salon (`POST /control/partners`, the only way a salon appears). Pops `true` once registered.
Future<bool?> openBeautySalonForm(BuildContext context, BeautyControlApi api, BeautyCities? cities) =>
    pushFormPage(context, _SalonForm(api: api, cities: cities));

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

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    String? required(String? v) => (v ?? '').trim().isEmpty ? s['beautyRequired'] : null;
    String? coordinate(String text, String other, double limit) {
      if (text.trim().isEmpty) return other.trim().isEmpty ? null : s['beautyErrLocation'];
      final n = _number(text);
      return n == null || n.abs() > limit ? s['beautyErrLocation'] : null;
    }

    Widget field(String id, TextEditingController c, String label,
            {String? Function(String?)? validator, int? max, String? helper}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: ZSpace.md),
          child: TextFormField(
            key: Key('beauty-form-$id'),
            controller: c,
            maxLength: max,
            decoration: InputDecoration(labelText: label, helperText: helper, helperMaxLines: 3, counterText: ''),
            validator: validator,
          ),
        );

    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(s['beautyRegister'], style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: ZSpace.md),
          field('name', _name, s['beautyName'], validator: required, max: 120),
          if (_cities.isEmpty)
            field('city', _city, s['beautyCitySlug'], validator: required, max: 40)
          else
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.md),
              child: DropdownButtonFormField<String>(
                key: const Key('beauty-form-city'),
                decoration: InputDecoration(labelText: s['beautyCity']),
                items: [for (final e in _cities.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                onChanged: (v) => _city.text = v ?? '',
                validator: (v) => v == null ? s['beautyRequired'] : null,
              ),
            ),
          field('address', _address, s['beautyAddress'], max: 240),
          field('latitude', _latitude, s['beautyLatitude'],
              validator: (v) => coordinate(v ?? '', _longitude.text, 90)),
          field('longitude', _longitude, s['beautyLongitude'],
              validator: (v) => coordinate(v ?? '', _latitude.text, 180)),
          field('timezone', _timezone, s['beautyTimezone'], max: 64, helper: s['beautyTimezoneHelp']),
          field('member', _member, s['beautyOwner'], validator: required, max: 128, helper: s['beautyOwnerHelp']),
          FilledButton(
            key: const Key('beauty-form-save'),
            onPressed: _saving ? null : _save,
            child: Text(s['beautyRegister']),
          ),
        ],
      ),
    );
  }
}
