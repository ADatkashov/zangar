import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/biz_colors.dart';
import 'onboarding_api.dart';
import 'onboarding_text.dart';
import 'onboarding_options.dart';
import 'onboarding_logo.dart';

/// Short-lived field builder. The flow owns editing controllers and form state.
class OnboardingFields {
  const OnboardingFields(
    this.context,
    this.choices,
    this.controller,
    this.busy,
  );
  final BuildContext context;
  final OnboardingOptions choices;
  final TextEditingController Function(String) controller;
  final bool busy;
  String text(String key) => onboardingText(context, key);
  Widget _fieldLabel(
    String label, {
    bool required = false,
    bool dense = false,
  }) => Padding(
    padding: EdgeInsets.only(bottom: dense ? 3 : 6),
    child: Row(
      children: [
        Flexible(
          child: Text(
            label,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        if (required)
          const Text(
            ' *',
            style: TextStyle(
              color: BizColors.danger,
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    ),
  );

  InputDecoration _pillDecoration({
    IconData? prefix,
    String? hint,
    bool dense = false,
    double iconHeight = 44,
  }) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(dense ? 16 : 24),
          borderSide: BorderSide(color: color, width: width),
        );
    final scheme = Theme.of(context).colorScheme;
    // Ref 06 uses lavender hairlines on the light theme.
    final line = dense && scheme.brightness == Brightness.light
        ? const Color(0xFFE0D7F6)
        : scheme.outlineVariant;
    return InputDecoration(
      hintText: hint,
      hintMaxLines: 3,
      prefixIcon: prefix == null
          ? null
          : dense
          // Multiline fields keep the glyph on the first line (ref 06).
          ? SizedBox(
              width: 48,
              height: iconHeight,
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Icon(prefix, size: 20),
                ),
              ),
            )
          : Icon(prefix),
      isDense: dense,
      contentPadding: dense
          ? const EdgeInsets.symmetric(horizontal: 14, vertical: 11)
          : null,
      prefixIconConstraints: dense
          ? const BoxConstraints(minWidth: 48, minHeight: 44)
          : null,
      border: border(line),
      enabledBorder: border(line),
      focusedBorder: border(scheme.primary, 1.5),
    );
  }

  Widget _field(
    String key,
    IconData icon, {
    String? label,
    bool optional = false,
    int? limit,
    int? cap,
    int lines = 1,
    TextInputType? keyboard,
    List<TextInputFormatter>? formatters,
    String? hintKey,
    bool dense = false,
    bool marked = true,
  }) => Padding(
    padding: EdgeInsets.only(bottom: dense ? 6 : 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _fieldLabel(
          '${label ?? text(key)}${optional && marked ? ' (${text('optional')})' : ''}',
          required: !optional,
          dense: dense,
        ),
        _counted(
          dense && lines > 1 ? limit : null,
          controller(key),
          TextFormField(
            key: ValueKey(key),
            controller: controller(key),
            maxLength: limit,
            maxLines: lines,
            enabled: !busy,
            keyboardType: keyboard,
            inputFormatters: [...?formatters, if (cap != null) LengthLimitingTextInputFormatter(cap)],
            style: dense ? Theme.of(context).textTheme.bodyMedium : null,
            decoration:
                _pillDecoration(
                  prefix: icon,
                  hint: text(hintKey ?? '${key}Hint'),
                  dense: dense,
                  iconHeight: lines > 1 ? 80 : 44,
                ).copyWith(
                  counterText: dense && limit != null ? '' : null,
                  contentPadding: dense && lines > 1
                      ? const EdgeInsets.fromLTRB(14, 10, 14, 22)
                      : null,
                ),
            validator: (value) => !optional && (value?.trim().isEmpty ?? true)
                ? text('required')
                : null,
          ),
        ),
      ],
    ),
  );

  /// Ref 06 keeps the character counter inside the description box.
  Widget _counted(int? limit, TextEditingController input, Widget field) {
    if (limit == null) return field;
    return Stack(
      children: [
        field,
        Positioned(
          right: 14,
          bottom: 8,
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: input,
            builder: (context, value, _) => Text(
              '${value.text.characters.length}/$limit',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ),
      ],
    );
  }

  Widget _select(
    String key,
    String options,
    String? value,
    ValueChanged<String?> change, {
    bool dense = false,
  }) {
    final entries = choices.items(options);
    return Padding(
      padding: EdgeInsets.only(bottom: dense ? 6 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _fieldLabel(text(key), required: true, dense: dense),
          DropdownButtonFormField<String>(
            initialValue: entries.any((item) => item['slug'] == value)
                ? value
                : null,
            decoration: _pillDecoration(
              prefix: options == 'sectors'
                  ? Icons.grid_view_rounded
                  : Icons.location_on_outlined,
              hint: text('${key}Hint'),
              dense: dense,
            ),
            isExpanded: true,
            style: dense
                ? Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                  )
                : null,
            icon: dense ? const Icon(Icons.keyboard_arrow_down) : null,
            iconSize: dense ? 22 : 24,
            items: [
              for (final entry in entries)
                DropdownMenuItem(
                  value: entry['slug'] as String,
                  child: Text(choices.nameOf(entry)),
                ),
            ],
            onChanged: busy ? null : change,
            validator: (value) => value == null ? text('required') : null,
          ),
        ],
      ),
    );
  }

  List<Widget> representative({
    required OnboardingData? policy,
    required bool accepted,
    required ValueChanged<bool> onConsent,
    required VoidCallback refresh,
  }) => [
    _field('firstName', Icons.person_outline, cap: 80),
    _field('lastName', Icons.person_outline, cap: 80),
    _field('patronymic', Icons.person_outline, optional: true, cap: 80),
    _field(
      'email',
      Icons.mail_outline,
      cap: 254,
      optional: true,
      keyboard: TextInputType.emailAddress,
    ),
    _field('position', Icons.business_center_outlined, optional: true, cap: 120),
    if (policy != null) ...[
      if (policy['testOnly'] == true) Text(text('testPolicy')),
      // Refs 04: the terms/privacy links sit under the Continue button
      // (rendered in build); the explicit consent checkbox stays above it.
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        value: accepted,
        onChanged: busy ? null : (value) => onConsent(value == true),
        title: Text(text('accept')),
      ),
    ] else ...[
      Text(text('policy_required')),
      TextButton(onPressed: busy ? null : refresh, child: Text(text('retry'))),
    ],
  ];

  Widget _legalFormCard(
    String legalForm,
    ValueChanged<String> onForm,
    String form,
    IconData icon,
    String subKey,
  ) {
    final selected = legalForm == form;
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Expanded(
      child: Material(
        color: selected
            ? (dark ? BizColors.brandSurfaceDark : BizColors.brandSurface)
            : theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected
                ? BizColors.brand
                : theme.colorScheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          key: Key('legal-form-$form'),
          borderRadius: BorderRadius.circular(16),
          onTap: busy ? null : () => onForm(form),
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
                              ? BizColors.brand
                              : theme.colorScheme.outline,
                          width: 2,
                        ),
                      ),
                      child: selected
                          ? const Center(
                              child: Icon(
                                Icons.circle,
                                size: 11,
                                color: BizColors.brand,
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(width: 10),
                    Icon(icon, color: BizColors.brand, size: 26),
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

  List<Widget> company({
    required String legalForm,
    required String? sector,
    required ValueChanged<String> onForm,
    required ValueChanged<String?> onSector,
  }) => [
    _fieldLabel(text('legalForm'), required: true),
    Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          _legalFormCard(
            legalForm,
            onForm,
            'LLP',
            Icons.storefront_outlined,
            'legalFormLlpSub',
          ),
          const SizedBox(width: 10),
          _legalFormCard(
            legalForm,
            onForm,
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
      label: text(legalForm == 'LLP' ? 'bin' : 'iinBin'),
      hintKey: legalForm == 'LLP' ? 'binHint' : 'iinBinHint',
      keyboard: TextInputType.number,
      limit: 12,
      formatters: [FilteringTextInputFormatter.digitsOnly],
    ),
    _field('officialName', Icons.storefront_outlined, cap: 120),
    _select('sector', 'sectors', sector, onSector),
  ];

  List<Widget> profile({
    required String? logoUrl,
    required String? city,
    required ValueChanged<String?> onCity,
    required VoidCallback chooseLogo,
    required VoidCallback deleteLogo,
  }) => [
    _fieldLabel(text('logo')),
    if (logoUrl != null) ...[
      OnboardingLogo(logoUrl),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: busy ? null : deleteLogo,
          child: Text(text('remove')),
        ),
      ),
      const SizedBox(height: 4),
    ] else
      OnboardingLogoPicker(onTap: busy ? null : chooseLogo),
    _field('tradeName', Icons.storefront_outlined, dense: true, cap: 120),
    _field(
      'description',
      Icons.description_outlined,
      lines: 3,
      limit: 300,
      dense: true,
    ),
    _select('city', 'cities', city, onCity, dense: true),
    _field('address', Icons.map_outlined, dense: true, cap: 240),
    _field(
      'phone',
      Icons.phone_outlined,
      keyboard: TextInputType.phone,
      dense: true,
    ),
    _field(
      'whatsapp',
      Icons.chat_outlined,
      label: text('whatsappLabel'),
      optional: true,
      marked: false,
      keyboard: TextInputType.phone,
      dense: true,
    ),
  ];
}
