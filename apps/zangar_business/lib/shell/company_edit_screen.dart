import '../ui/biz_chrome.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../onboarding/onboarding_api.dart';
import '../ui/biz_colors.dart';
import '../ui/strings.dart';
import 'company_profile.dart';
import '../ui/unsaved_changes_guard.dart';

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
  /// Registration number of the approved application: shown read-only, never sent.
  (String label, String number)? _registration;
  bool _busy = false;
  String? _error;

  static final _phoneRe = RegExp(r'^\+[1-9][0-9]{7,14}$');

  bool _citiesRequested = false;

  @override
  void initState() {
    super.initState();
    _city = widget.initial.citySlug;
    // Live counters and the header trade name (ref 63) follow the typing.
    for (final controller in [_tradeName, _description, _address]) {
      controller.addListener(() {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_citiesRequested) {
      _citiesRequested = true;
      _loadCities();
      _loadRegistration();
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

  Future<void> _loadRegistration() async {
    try {
      final company = (await widget.api.load())['company'];
      if (company is! Map) return;
      final number = company['registrationNumber']?.toString().trim() ?? '';
      if (!mounted || number.isEmpty) return;
      setState(() => _registration = (company['legalForm'] == 'SOLE_TRADER' ? 'companyIin' : 'companyBin', number));
    } catch (_) {
      // Not the representative's account or an older server: the row stays absent.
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

  /// Ref-63 field label above the input; [required] adds the red star.
  Widget _label(Strings s, String text, {bool required = false}) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.xs),
      child: RichText(
        text: TextSpan(
          style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          children: [
            TextSpan(text: text),
            if (required) const TextSpan(text: ' *', style: TextStyle(color: BizColors.danger)),
          ],
        ),
      ),
    );
  }

  Widget _counter(int length, int max) {
    final t = Theme.of(context).textTheme;
    return Align(
      alignment: Alignment.centerRight,
      child: Padding(
        padding: const EdgeInsets.only(top: ZSpace.xs),
        child: Text('$length/$max', style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
      ),
    );
  }

  Widget _legalRow(IconData icon, String label, String value, Key key) {
    final t = Theme.of(context).textTheme;
    final colors = ZangarColors.of(context);
    return Row(
      children: [
        Icon(icon, color: BizColors.brand, size: 20),
        const SizedBox(width: ZSpace.sm),
        Flexible(flex: 2, child: Text(label, style: t.bodySmall?.copyWith(color: colors.muted))),
        const SizedBox(width: ZSpace.sm),
        Expanded(
          flex: 3,
          child: Text(
            value,
            key: key,
            textAlign: TextAlign.end,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: ZSpace.xs),
        Icon(Icons.lock_outline, size: 16, color: colors.muted),
      ],
    );
  }

  InputDecoration _box({IconData? prefix}) => InputDecoration(
        prefixIcon: prefix == null ? null : Icon(prefix, color: BizColors.brand),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        prefixIconConstraints: const BoxConstraints(minWidth: 48, minHeight: 40),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFA98CF5))),
        isDense: true,
        counterText: '', // the live counter below the field is the only one (ref 63)
      );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return UnsavedChangesGuard(controllers: [_tradeName, _description, _address, _phone, _whatsapp], child: Scaffold(
      appBar: BizAppBar(title: Text(s['companyEdit'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          // Ref 63 header card: logo tile, trade name, verified pill.
          ZCard(
            key: const Key('company-edit-card'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(Icons.apartment_outlined, color: BizColors.brand, size: 40),
                    ),
                    const SizedBox(width: ZSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _tradeName.text.trim().isEmpty ? (widget.initial.tradeName ?? '') : _tradeName.text.trim(),
                            key: const Key('company-edit-name'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          if (widget.initial.status == 'ACTIVE') ...[
                            const SizedBox(height: ZSpace.xs),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(color: BizColors.successSurface, borderRadius: BorderRadius.circular(999)),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.check_circle, size: 14, color: BizColors.success),
                                  const SizedBox(width: 4),
                                  Text(s['companyVerified'], style: t.bodySmall?.copyWith(color: BizColors.success, fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.lg),
                _label(s, s['companyPublicName'], required: true),
                TextField(
                  key: const Key('company-trade-name'),
                  controller: _tradeName,
                  maxLength: 120,
                  decoration: _box(),
                ),
                const SizedBox(height: ZSpace.md),
                _label(s, s['companyActivity']),
                TextField(
                  key: const Key('company-description'),
                  controller: _description,
                  maxLength: 300,
                  minLines: 2,
                  maxLines: 3,
                  decoration: _box(),
                ),
                _counter(_description.text.trim().length, 300),
                const SizedBox(height: ZSpace.sm),
                _label(s, s['companyPhone'], required: true),
                TextField(
                  key: const Key('company-phone'),
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: _box(prefix: Icons.call_outlined),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          // Legal identity is server-owned: shown read-only with a lock.
          Container(
            key: const Key('company-legal-card'),
            padding: const EdgeInsets.all(ZSpace.md),
            decoration: BoxDecoration(
              color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s['companyLegalTitle'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: ZSpace.sm),
                _legalRow(Icons.apartment_outlined, s['companyLegalName'], widget.initial.legalName ?? '—', const Key('company-legal-name')),
                if (_registration case (final label, final number)) ...[
                  const SizedBox(height: ZSpace.sm),
                  _legalRow(Icons.badge_outlined, s[label], number, const Key('company-registration-number')),
                ],
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Container(
            padding: const EdgeInsets.all(ZSpace.md),
            decoration: BoxDecoration(
              color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, color: BizColors.brand, size: 22),
                const SizedBox(width: ZSpace.sm),
                Expanded(child: Text(s['companyLegalNote'], style: t.bodyMedium)),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          // Editable fields the mock omits; the server contract requires city and address.
          ZCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s['companyMoreContacts'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: ZSpace.md),
                _label(s, s['companyCity']),
                if (_cities != null && _cities!.isNotEmpty)
                  DropdownButtonFormField<String>(
                    key: const Key('company-city'),
                    initialValue: _cities!.any((c) => c.$1 == _city) ? _city : null,
                    decoration: _box(),
                    items: [for (final c in _cities!) DropdownMenuItem(value: c.$1, child: Text(c.$2))],
                    onChanged: _busy ? null : (v) => setState(() => _city = v),
                  )
                else
                  TextField(
                    key: const Key('company-city'),
                    controller: TextEditingController(text: _city ?? ''),
                    onChanged: (v) => _city = v,
                    decoration: _box(),
                  ),
                const SizedBox(height: ZSpace.md),
                _label(s, s['address']),
                TextField(
                  key: const Key('company-address'),
                  controller: _address,
                  maxLength: 240,
                  decoration: _box(),
                ),
                const SizedBox(height: ZSpace.md),
                _label(s, s['companyWhatsapp']),
                TextField(
                  key: const Key('company-whatsapp'),
                  controller: _whatsapp,
                  keyboardType: TextInputType.phone,
                  decoration: _box(),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                Text(
                  _error!,
                  key: const Key('company-edit-error'),
                  style: t.bodyMedium?.copyWith(color: colors.danger),
                ),
                const SizedBox(height: ZSpace.sm),
              ],
              FilledButton(
                key: const Key('company-save'),
                onPressed: _busy ? null : _save,
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md)),
                child: Text(s['companySaveChanges']),
              ),
            ],
          ),
        ),
      ),
    ));
  }
}
