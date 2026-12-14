import '../ui/biz_chrome.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../onboarding/onboarding_api.dart';
import '../ui/strings.dart';
import 'company_profile.dart';

/// Edits the approved company's editable profile (`PUT /partner/profile`).
/// Legal identity fields (official name, registration number, sector) are server-owned
/// and are never sent from here; the server stays the validator and answers 422/400
/// for anything it rejects, which this screen shows instead of guessing locally.
class CompanyEditScreen extends StatefulWidget {
  const CompanyEditScreen({super.key, required this.api, required this.initial});
  final OnboardingApi api;
  final CompanyProfile initial;

  @override
  State<CompanyEditScreen> createState() => _CompanyEditScreenState();
}

class _CompanyEditScreenState extends State<CompanyEditScreen> {
  late final _tradeName = TextEditingController(text: widget.initial.tradeName ?? '');
  late final _description = TextEditingController(text: widget.initial.description ?? '');
  late final _address = TextEditingController(text: widget.initial.address ?? '');
  late final _phone = TextEditingController(text: widget.initial.phone ?? '');
  late final _whatsapp = TextEditingController(text: widget.initial.whatsapp ?? '');
  String? _city;
  List<(String slug, String label)>? _cities;
  bool _busy = false;
  String? _error;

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
    _description.dispose();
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
        _description.text.trim().isNotEmpty &&
        _description.text.trim().length <= 300 &&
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
        'description': _description.text.trim(),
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

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: BizAppBar(title: Text(s['companyEdit'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          TextField(
            key: const Key('company-trade-name'),
            controller: _tradeName,
            maxLength: 120,
            decoration: InputDecoration(labelText: s['companyTradeName']),
          ),
          const SizedBox(height: ZSpace.md),
          TextField(
            key: const Key('company-description'),
            controller: _description,
            maxLength: 300,
            maxLines: 3,
            decoration: InputDecoration(labelText: s['companyDescription']),
          ),
          const SizedBox(height: ZSpace.md),
          if (_cities != null && _cities!.isNotEmpty)
            DropdownButtonFormField<String>(
              key: const Key('company-city'),
              initialValue: _cities!.any((c) => c.$1 == _city) ? _city : null,
              decoration: InputDecoration(labelText: s['companyCity']),
              items: [for (final c in _cities!) DropdownMenuItem(value: c.$1, child: Text(c.$2))],
              onChanged: _busy ? null : (v) => setState(() => _city = v),
            )
          else
            TextField(
              key: const Key('company-city'),
              controller: TextEditingController(text: _city ?? ''),
              onChanged: (v) => _city = v,
              decoration: InputDecoration(labelText: s['companyCity']),
            ),
          const SizedBox(height: ZSpace.md),
          TextField(
            key: const Key('company-address'),
            controller: _address,
            maxLength: 240,
            decoration: InputDecoration(labelText: s['address']),
          ),
          const SizedBox(height: ZSpace.md),
          TextField(
            key: const Key('company-phone'),
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(labelText: s['companyPhone']),
          ),
          const SizedBox(height: ZSpace.md),
          TextField(
            key: const Key('company-whatsapp'),
            controller: _whatsapp,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(labelText: s['companyWhatsapp']),
          ),
          if (_error != null) ...[
            const SizedBox(height: ZSpace.md),
            Text(
              _error!,
              key: const Key('company-edit-error'),
              style: t.bodyMedium?.copyWith(color: ZangarColors.of(context).danger),
            ),
          ],
          const SizedBox(height: ZSpace.lg),
          FilledButton(
            key: const Key('company-save'),
            onPressed: _busy ? null : _save,
            child: Text(s['save']),
          ),
        ],
      ),
    );
  }
}
