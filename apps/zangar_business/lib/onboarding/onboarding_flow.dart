import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'onboarding_api.dart';
import 'onboarding_frame.dart';
import 'onboarding_text.dart';

enum OnboardingStep {
  representative,
  company,
  profile,
  review,
  pending,
  rejected,
  active,
}

OnboardingStep onboardingStep(OnboardingData data, {String? policyVersion}) {
  switch (data['status']) {
    case 'SUBMITTED':
    case 'UNDER_REVIEW':
    case 'APPROVED':
      return OnboardingStep.pending;
    case 'REJECTED':
      return OnboardingStep.rejected;
    case 'ACTIVE':
      return OnboardingStep.active;
  }
  switch (data['correctionStage']) {
    case 'representative':
      return OnboardingStep.representative;
    case 'company':
      return OnboardingStep.company;
    case 'profile':
      return OnboardingStep.profile;
  }
  final representative = data['representative'] as Map?;
  if (representative == null ||
      (policyVersion != null &&
          representative['policyVersion'] != policyVersion)) {
    return OnboardingStep.representative;
  }
  if (data['company'] == null) return OnboardingStep.company;
  if (data['profile'] == null) return OnboardingStep.profile;
  return OnboardingStep.review;
}

class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({
    super.key,
    required this.api,
    required this.onSignOut,
    required this.cabinet,
  });

  final OnboardingApi api;
  final Future<void> Function() onSignOut;
  final WidgetBuilder cabinet;

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow>
    with WidgetsBindingObserver {
  final _form = GlobalKey<FormState>();
  final _fields = <String, TextEditingController>{};
  OnboardingData? _application;
  OnboardingData? _setup;
  OnboardingStep? _step;
  bool _busy = false;
  bool _accepted = false;
  bool _inCabinet = false;
  String? _error;
  String? _logoUrl;
  String? _submitKey;
  (String, String)? _supportRetry;
  String _legalForm = 'LLP';
  String? _sector;
  String? _city;

  String text(String key) => onboardingText(context, key);
  OnboardingApi get api => widget.api;
  OnboardingData get application => _application ?? const {};
  OnboardingData? get policy => _setup?['policy'] as OnboardingData?;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        (_step == OnboardingStep.pending || _step == OnboardingStep.rejected)) {
      _refresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on OnboardingException catch (e) {
      if (e.code == 'policy_required') {
        try {
          _setup = await api.setup();
        } on Exception {
          _setup = null;
        }
        if (mounted) {
          _apply(application, OnboardingStep.representative);
          setState(() => _accepted = false);
        }
      }
      if (mounted) setState(() => _error = e.code);
    } on Exception {
      if (mounted) setState(() => _error = 'offline');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refresh() => _run(() async {
    final data = await api.load();
    final step = onboardingStep(data);
    if (step.index <= OnboardingStep.review.index ||
        step == OnboardingStep.active) {
      if (step != OnboardingStep.active || data['id'] != null) {
        _setup = await api.setup();
      }
    }
    if (!mounted) return;
    _apply(data);
    if (data['status'] == 'ACTIVE' && data['id'] == null) {
      setState(() => _inCabinet = true);
    }
    await _loadLogo();
  });

  Future<void> _loadLogo() async {
    if (application['hasLogo'] != true) return;
    try {
      final url = await api.logoUrl();
      if (mounted) setState(() => _logoUrl = url);
    } on Exception {
      if (mounted) setState(() => _logoUrl = null);
    }
  }

  void _apply(OnboardingData data, [OnboardingStep? next]) {
    if (!mounted) return;
    final step =
        next ??
        onboardingStep(data, policyVersion: policy?['version'] as String?);
    if (step != _step) _fill(data, step);
    setState(() {
      _application = data;
      _step = step;
      if (data['hasLogo'] != true) _logoUrl = null;
    });
  }

  void _fill(OnboardingData data, OnboardingStep step) {
    final section = data[step.name] as Map?;
    if (section != null) {
      for (final entry in section.entries) {
        if (entry.key is String && entry.value is String) {
          _controller(entry.key as String).text = entry.value as String;
        }
      }
    }
    if (step == OnboardingStep.representative) {
      _accepted =
          section != null && section['policyVersion'] == policy?['version'];
    }
    if (step == OnboardingStep.company) {
      _legalForm = section?['legalForm'] as String? ?? 'LLP';
      _sector = section?['sector'] as String?;
    }
    if (step == OnboardingStep.profile) _city = section?['city'] as String?;
  }

  TextEditingController _controller(String key) =>
      _fields.putIfAbsent(key, TextEditingController.new);

  Map<String, String?> _values(List<String> keys) => {
    for (final key in keys)
      key: _controller(key).text.trim().isEmpty
          ? null
          : _controller(key).text.trim(),
  };

  void _save() {
    if (_form.currentState?.validate() != true) return;
    final step = _step!;
    final body = switch (step) {
      OnboardingStep.representative => {
        ..._values([
          'firstName',
          'lastName',
          'patronymic',
          'email',
          'position',
        ]),
        'policyVersion': policy?['version'] as String?,
      },
      OnboardingStep.company => {
        ..._values(['registrationNumber', 'officialName']),
        'legalForm': _legalForm,
        'sector': _sector,
      },
      OnboardingStep.profile => {
        ..._values([
          'tradeName',
          'description',
          'address',
          'phone',
          'whatsapp',
        ]),
        'city': _city,
      },
      _ => <String, String?>{},
    };
    final next = OnboardingStep.values[step.index + 1];
    _run(() async {
      _submitKey = null;
      _apply(await api.save(step.name, body), next);
    });
  }

  void _submit() => _run(() async {
    final key = _submitKey ??= OnboardingApi.requestId();
    _apply(await api.submit(key));
    _submitKey = null;
  });

  void _chooseLogo() => _run(() async {
    final image = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (image == null) return;
    if (await image.length() > 5 * 1024 * 1024) {
      throw const OnboardingException('logo_too_large');
    }
    _apply(await api.uploadLogo(await image.readAsBytes()), _step);
    await _loadLogo();
  });

  void _editRejected() => _run(() async {
    _setup ??= await api.setup();
    final data = await api.edit();
    final stage = switch (data['correctionStage']) {
      'representative' => OnboardingStep.representative,
      'company' => OnboardingStep.company,
      _ => OnboardingStep.profile,
    };
    _apply(data, stage);
    await _loadLogo();
  });

  Future<void> _editSections() async {
    final step = await showModalBottomSheet<OnboardingStep>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final step in OnboardingStep.values.take(3))
              ListTile(
                title: Text(text(step.name)),
                onTap: () => Navigator.pop(context, step),
              ),
          ],
        ),
      ),
    );
    if (step != null && mounted) _apply(application, step);
  }

  Future<void> _openDocument(String link) async {
    final uri = Uri.tryParse(link);
    if (uri == null || uri.scheme != 'https' || !await launchUrl(uri)) {
      if (mounted) setState(() => _error = 'offline');
    }
  }

  Future<void> _support() async {
    String message = '';
    final send = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(text('support')),
        content: TextField(
          maxLength: 1000,
          maxLines: 4,
          decoration: InputDecoration(labelText: text('supportMessage')),
          onChanged: (value) => message = value.trim(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(text('close')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(text('send')),
          ),
        ],
      ),
    );
    if (send != true || message.length < 5 || !mounted) return;
    await _run(() async {
      final previous = _supportRetry;
      final key = previous != null && previous.$1 == message
          ? previous.$2
          : OnboardingApi.requestId();
      _supportRetry = (message, key);
      await api.contactSupport(key, message);
      _supportRetry = null;
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(text('supportSent'))));
      }
    });
  }

  /// Refs 04-06: the label sits above the field (with a red star when
  /// required); the input itself only carries the hint.
  Widget _fieldLabel(String label, {bool required = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Flexible(
          child: Text(
            label,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        if (required)
          const Text(' *', style: TextStyle(color: Color(0xFFE5484D), fontWeight: FontWeight.w700)),
      ],
    ),
  );

  InputDecoration _pillDecoration({IconData? prefix, String? hint}) => InputDecoration(
    hintText: hint,
    prefixIcon: prefix == null ? null : Icon(prefix),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(24),
      borderSide: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(24),
      borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 1.5),
    ),
  );

  Widget _field(
    String key,
    IconData icon, {
    String? label,
    bool optional = false,
    int? limit,
    int lines = 1,
    TextInputType? keyboard,
    List<TextInputFormatter>? formatters,
    String? hintKey,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _fieldLabel(
          '${label ?? text(key)}${optional ? ' (${text('optional')})' : ''}',
          required: !optional,
        ),
        TextFormField(
          key: ValueKey(key),
          controller: _controller(key),
          maxLength: limit,
          maxLines: lines,
          enabled: !_busy,
          keyboardType: keyboard,
          inputFormatters: formatters,
          decoration: _pillDecoration(prefix: icon, hint: text(hintKey ?? '${key}Hint')),
          validator: (value) => !optional && (value?.trim().isEmpty ?? true)
              ? text('required')
              : null,
        ),
      ],
    ),
  );

  List<OnboardingData> _options(String name) =>
      (_setup?[name] as List? ?? const []).cast<OnboardingData>();

  String _optionName(OnboardingData option) {
    return option[switch (Localizations.localeOf(context).languageCode) {
          'kk' => 'nameKk',
          'en' => 'nameEn',
          _ => 'nameRu',
        }]
        as String;
  }

  String? _optionLabel(String name, String? slug) {
    for (final item in _options(name)) {
      if (item['slug'] == slug) return _optionName(item);
    }
    return slug;
  }

  Widget _select(
    String key,
    String options,
    String? value,
    ValueChanged<String?> change,
  ) {
    final entries = _options(options);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _fieldLabel(text(key), required: true),
          DropdownButtonFormField<String>(
            initialValue: entries.any((item) => item['slug'] == value)
                ? value
                : null,
            decoration: _pillDecoration(
              prefix: options == 'sectors' ? Icons.grid_view_rounded : Icons.location_on_outlined,
              hint: text('${key}Hint'),
            ),
            isExpanded: true,
        items: [
          for (final entry in entries)
            DropdownMenuItem(
              value: entry['slug'] as String,
              child: Text(_optionName(entry)),
            ),
        ],
        onChanged: _busy ? null : change,
        validator: (value) => value == null ? text('required') : null,
          ),
        ],
      ),
    );
  }

  List<Widget> _representative() => [
    _field('firstName', Icons.person_outline),
    _field('lastName', Icons.person_outline),
    _field('patronymic', Icons.person_outline, optional: true),
    _field(
      'email',
      Icons.mail_outline,
      optional: true,
      keyboard: TextInputType.emailAddress,
    ),
    _field('position', Icons.business_center_outlined, optional: true),
    if (policy != null) ...[
      if (policy!['testOnly'] == true) Text(text('testPolicy')),
      // Refs 04: the terms/privacy links sit under the Continue button
      // (rendered in build); the explicit consent checkbox stays above it.
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        value: _accepted,
        onChanged: _busy
            ? null
            : (value) => setState(() => _accepted = value == true),
        title: Text(text('accept')),
      ),
    ] else ...[
      Text(text('policy_required')),
      TextButton(
        onPressed: _busy ? null : _refresh,
        child: Text(text('retry')),
      ),
    ],
  ];

  Widget _legalFormCard(String form, IconData icon, String subKey) {
    final selected = _legalForm == form;
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Expanded(
      child: Material(
        color: selected
            ? (dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF))
            : theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected
                ? const Color(0xFF7025EF)
                : theme.colorScheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          key: Key('legal-form-$form'),
          borderRadius: BorderRadius.circular(16),
          onTap: _busy ? null : () => setState(() => _legalForm = form),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected
                              ? const Color(0xFF7025EF)
                              : theme.colorScheme.outline,
                          width: 2,
                        ),
                      ),
                      child: selected
                          ? const Center(
                              child: Icon(
                                Icons.circle,
                                size: 11,
                                color: Color(0xFF7025EF),
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(width: 10),
                    Icon(icon, color: const Color(0xFF7025EF), size: 26),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  text(form),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  text(subKey),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _company() => [
    _fieldLabel(text('legalForm'), required: true),
    Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          _legalFormCard(
            'LLP',
            Icons.storefront_outlined,
            'legalFormLlpSub',
          ),
          const SizedBox(width: 10),
          _legalFormCard(
            'SOLE_TRADER',
            Icons.business_center_outlined,
            'legalFormStSub',
          ),
        ],
      ),
    ),
    _field(
      'registrationNumber',
      Icons.badge_outlined,
      label: text(_legalForm == 'LLP' ? 'bin' : 'iinBin'),
      hintKey: _legalForm == 'LLP' ? 'binHint' : 'iinBinHint',
      keyboard: TextInputType.number,
      limit: 12,
      formatters: [FilteringTextInputFormatter.digitsOnly],
    ),
    _field('officialName', Icons.storefront_outlined),
    _select('sector', 'sectors', _sector, (value) => _sector = value),
  ];

  List<Widget> _profile() => [
    _fieldLabel(text('logo')),
    if (_logoUrl != null) ...[
      _logo(),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: _busy
              ? null
              : () => _run(() async {
                  _apply(await api.deleteLogo(), _step);
                }),
          child: Text(text('remove')),
        ),
      ),
      const SizedBox(height: 4),
    ] else
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Ref 06: tappable dashed add-logo tile next to the format hint.
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: const Key('logo-add'),
                borderRadius: BorderRadius.circular(16),
                onTap: _busy ? null : _chooseLogo,
                child: Container(
                  width: 118,
                  height: 104,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFF7025EF).withValues(alpha: 0.55),
                      width: 1.5,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.photo_camera_outlined,
                        color: Color(0xFF7025EF),
                        size: 32,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        text('upload'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF7025EF),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFF2E2350)
                      : const Color(0xFFF1EBFF),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(text('logoHint')),
              ),
            ),
          ],
        ),
      ),
    _field('tradeName', Icons.storefront_outlined),
    _field('description', Icons.description_outlined, lines: 3, limit: 300),
    _select('city', 'cities', _city, (value) => _city = value),
    _field('address', Icons.map_outlined),
    _field('phone', Icons.phone_outlined, keyboard: TextInputType.phone),
    _field(
      'whatsapp',
      Icons.chat_outlined,
      optional: true,
      keyboard: TextInputType.phone,
    ),
  ];

  Widget _logo() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Image.network(
      _logoUrl!,
      height: 90,
      width: 90,
      fit: BoxFit.contain,
      semanticLabel: text('logo'),
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    ),
  );

  Widget _details({bool summary = false}) {
    final company = application['company'] as Map? ?? const {};
    final profile = application['profile'] as Map? ?? const {};
    final rep = application['representative'] as Map? ?? const {};
    final form = company['legalForm'] as String?;
    final rows = <(String, Object?)>[
      if (!summary) ('legalForm', form == null ? null : text(form)),
      (form == 'SOLE_TRADER' ? 'iinBin' : 'bin', company['registrationNumber']),
      if (!summary) ('officialName', company['officialName']),
      ('tradeName', profile['tradeName']),
      if (!summary) ('description', profile['description']),
      ('sector', _optionLabel('sectors', company['sector'] as String?)),
      ('city', _optionLabel('cities', profile['city'] as String?)),
      if (!summary) ...[
        ('address', profile['address']),
        ('phone', profile['phone']),
        ('whatsapp', profile['whatsapp']),
        for (final key in [
          'firstName',
          'lastName',
          'patronymic',
          'email',
          'position',
        ])
          (key, rep[key]),
      ],
    ].where((entry) => entry.$2 != null);
    // Refs 07/10: icon rows — label left / value right on review, stacked
    // label-over-value on the connected summary; sector reads as a pill.
    IconData iconFor(String key) => switch (key) {
      'legalForm' => Icons.storefront_outlined,
      'bin' || 'iinBin' => Icons.apartment_outlined,
      'officialName' || 'tradeName' => Icons.storefront_outlined,
      'description' => Icons.description_outlined,
      'sector' => Icons.grid_view_rounded,
      'city' => Icons.location_on_outlined,
      'address' => Icons.map_outlined,
      'phone' => Icons.call_outlined,
      'whatsapp' => Icons.chat_outlined,
      'email' => Icons.mail_outline,
      'position' => Icons.business_center_outlined,
      _ => Icons.person_outline,
    };
    Widget valueOf(String key, Object value) {
      if (key != 'sector') return Text(value.toString(), textAlign: summary ? TextAlign.start : TextAlign.end);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF2E2350)
              : const Color(0xFFF1EBFF),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.handyman_outlined, size: 15, color: Color(0xFF7025EF)),
            const SizedBox(width: 5),
            Text(value.toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );
    }

    final entries = rows.toList();
    if (summary) {
      // Ref 10 lists the company name first, then BIN/sector/city.
      entries.sort((a, b) {
        int rank(String k) => switch (k) {
          'tradeName' => 0,
          'bin' || 'iinBin' => 1,
          'sector' => 2,
          _ => 3,
        };
        return rank(a.$1).compareTo(rank(b.$1));
      });
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_logoUrl != null)
              Align(alignment: Alignment.centerLeft, child: _logo()),
            for (var i = 0; i < entries.length; i++) ...[
              if (i > 0 && !summary)
                Divider(
                  height: 1,
                  color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.6),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: summary
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(iconFor(entries[i].$1), color: const Color(0xFF7025EF), size: 22),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  text(entries[i].$1 == 'tradeName' ? 'companyNameLabel' : entries[i].$1),
                                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                                ),
                                valueOf(entries[i].$1, entries[i].$2!),
                              ],
                            ),
                          ),
                        ],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(iconFor(entries[i].$1), color: const Color(0xFF7025EF), size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 4,
                            child: Text(
                              text(entries[i].$1),
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 6,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: valueOf(entries[i].$1, entries[i].$2!),
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Lilac info note under the review/pending/active cards (refs 07/08/10).
  Widget _note(String key) => Container(
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF2E2350)
          : const Color(0xFFF1EBFF),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, color: Color(0xFF7025EF), size: 22),
        const SizedBox(width: 10),
        Expanded(child: Text(text(key))),
      ],
    ),
  );

  List<Widget> _pending() {
    final status = application['status'];
    final submitted = DateTime.tryParse(
      application['submittedAt']?.toString() ?? '',
    )?.toLocal();
    String? date;
    if (submitted != null) {
      const months = {
        'ru': ['янв', 'фев', 'мар', 'апр', 'мая', 'июн', 'июл', 'авг', 'сен', 'окт', 'ноя', 'дек'],
        'kk': ['қаң', 'ақп', 'нау', 'сәу', 'мам', 'мау', 'шіл', 'там', 'қыр', 'қаз', 'қар', 'жел'],
        'en': ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'],
      };
      final lang = Localizations.localeOf(context).languageCode;
      final mon = (months[lang] ?? months['ru']!)[submitted.month - 1];
      String two(int n) => n.toString().padLeft(2, '0');
      date =
          '${two(submitted.day)} $mon ${submitted.year}, ${two(submitted.hour)}:${two(submitted.minute)}';
    }
    // Ref 08: vertical timeline — violet check (done), ringed dot (current),
    // hollow ring (upcoming), with the line running through the nodes.
    Widget node(int index) {
      final done = index == 0 || (index == 2 && status == 'APPROVED');
      final current = index == 1 && status != 'SUBMITTED';
      if (done) {
        return Container(
          width: 28,
          height: 28,
          decoration: const BoxDecoration(color: Color(0xFF7025EF), shape: BoxShape.circle),
          child: const Icon(Icons.check, size: 16, color: Colors.white),
        );
      }
      if (current) {
        return Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFF7025EF), width: 2.5),
          ),
          child: const Center(
            child: Icon(Icons.circle, size: 11, color: Color(0xFF7025EF)),
          ),
        );
      }
      return Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
            width: 2,
          ),
        ),
      );
    }

    return [
      const OnboardingArt('pending'),
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, key) in [
                'submitted',
                'underReview',
                'decision',
                'activation',
              ].indexed) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      children: [
                        node(index),
                        if (index < 3)
                          Container(
                            width: 2,
                            height: 30,
                            color: const Color(0xFF7025EF).withValues(alpha: 0.35),
                          ),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              text(key),
                              style: TextStyle(
                                fontWeight: index <= 1 ? FontWeight.w700 : FontWeight.w600,
                                color: index <= 1
                                    ? null
                                    : Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                            if (index == 0 && date != null)
                              Text(
                                date,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
                              ),
                            if (index == 1)
                              Text(
                                text('underReviewSub'),
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
      _note('pendingNote'),
      OnboardingButton(
        label: text('refresh'),
        onPressed: _busy ? null : _refresh,
        icon: Icons.refresh,
        secondary: true,
      ),
      OnboardingButton(
        label: text('logout'),
        onPressed: _busy ? null : widget.onSignOut,
        secondary: true,
      ),
    ];
  }

  List<Widget> _rejected() => [
    const OnboardingArt('rejected'),
    Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.error_outline,
                  color: Color(0xFFE5484D),
                  size: 26,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    text('reason'),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.error.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                application['rejectionReason']?.toString() ?? '',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              text('corrections'),
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            for (final correction
                in application['corrections'] as List? ?? const [])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.check_box_outlined,
                      color: Color(0xFF7025EF),
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(correction.toString())),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
    OnboardingButton(
      label: text('fix'),
      onPressed: _busy ? null : _editRejected,
      icon: Icons.edit_outlined,
    ),
    OnboardingButton(
      label: text('support'),
      onPressed: _busy ? null : _support,
      icon: Icons.chat_outlined,
      secondary: true,
    ),
    OnboardingButton(
      label: text('logout'),
      onPressed: _busy ? null : widget.onSignOut,
      secondary: true,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    if (_inCabinet) return widget.cabinet(context);
    final step = _step;
    if (step == null) {
      return OnboardingFrame(
        title: text('pending'),
        children: [
          if (_busy)
            const Center(child: CircularProgressIndicator())
          else ...[
            Text(text(_error ?? 'offline')),
            OnboardingButton(label: text('retry'), onPressed: _refresh),
            OnboardingButton(
              label: text('logout'),
              onPressed: widget.onSignOut,
              secondary: true,
            ),
          ],
        ],
      );
    }
    final isForm = step.index < OnboardingStep.review.index;
    final children = switch (step) {
      OnboardingStep.representative => _representative(),
      OnboardingStep.company => _company(),
      OnboardingStep.profile => _profile(),
      OnboardingStep.review => [
        _details(),
        _note('reviewNote'),
        OnboardingButton(
          label: text('submit'),
          onPressed: _busy ? null : _submit,
          icon: Icons.send_outlined,
        ),
        OnboardingButton(
          label: text('edit'),
          onPressed: _busy ? null : _editSections,
          secondary: true,
        ),
      ],
      OnboardingStep.pending => _pending(),
      OnboardingStep.rejected => _rejected(),
      OnboardingStep.active => [
        const OnboardingArt('active'),
        _details(summary: true),
        _note('activeNote'),
        OnboardingButton(
          label: text('cabinet'),
          onPressed: () => setState(() => _inCabinet = true),
          icon: Icons.arrow_forward,
          iconAtEnd: true,
        ),
      ],
    };
    return OnboardingFrame(
      key: ValueKey(step),
      title: text(step.name),
      subtitle: step == OnboardingStep.rejected
          ? null
          : text('${step.name}Hint'),
      onBack:
          !_busy && step.index > 0 && step.index <= OnboardingStep.review.index
          ? () => _apply(application, OnboardingStep.values[step.index - 1])
          : null,
      children: [
        if (_busy) const LinearProgressIndicator(),
        if (_error != null)
          Semantics(
            liveRegion: true,
            child: Text(
              text(_error!),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (isForm)
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...children,
                OnboardingButton(
                  label: text('continue'),
                  onPressed:
                      _busy ||
                          (step == OnboardingStep.representative &&
                              (!_accepted || policy == null))
                      ? null
                      : _save,
                  icon: Icons.arrow_forward,
                  iconAtEnd: true,
                ),
                if (step == OnboardingStep.representative &&
                    policy != null &&
                    policy!['testOnly'] != true)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(text('policyPrefix')),
                        TextButton(
                          onPressed: () =>
                              _openDocument(policy!['termsUrl'] as String),
                          child: Text(text('terms')),
                        ),
                        Text(text('and')),
                        TextButton(
                          onPressed: () => _openDocument(
                            policy!['privacyUrl'] as String,
                          ),
                          child: Text(text('privacy')),
                        ),
                      ],
                    ),
                  ),
                if (step == OnboardingStep.company)
                  const OnboardingArt('active'),
                if (step == OnboardingStep.representative)
                  OnboardingButton(
                    label: text('logout'),
                    onPressed: _busy ? null : widget.onSignOut,
                    secondary: true,
                  ),
              ],
            ),
          )
        else
          ...children,
      ],
    );
  }
}
