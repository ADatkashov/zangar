import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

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
  Widget _fieldLabel(String label, {bool required = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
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
              color: Color(0xFFE5484D),
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    ),
  );

  InputDecoration _pillDecoration({IconData? prefix, String? hint}) =>
      InputDecoration(
        hintText: hint,
        prefixIcon: prefix == null ? null : Icon(prefix),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide(
            color: Theme.of(context).colorScheme.primary,
            width: 1.5,
          ),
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
          controller: controller(key),
          maxLength: limit,
          maxLines: lines,
          enabled: !busy,
          keyboardType: keyboard,
          inputFormatters: formatters,
          decoration: _pillDecoration(
            prefix: icon,
            hint: text(hintKey ?? '${key}Hint'),
          ),
          validator: (value) => !optional && (value?.trim().isEmpty ?? true)
              ? text('required')
              : null,
        ),
      ],
    ),
  );

  Widget _select(
    String key,
    String options,
    String? value,
    ValueChanged<String?> change,
  ) {
    final entries = choices.items(options);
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
              prefix: options == 'sectors'
                  ? Icons.grid_view_rounded
                  : Icons.location_on_outlined,
              hint: text('${key}Hint'),
            ),
            isExpanded: true,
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
    _field('officialName', Icons.storefront_outlined),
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
                onTap: busy ? null : chooseLogo,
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
    _select('city', 'cities', city, onCity),
    _field('address', Icons.map_outlined),
    _field('phone', Icons.phone_outlined, keyboard: TextInputType.phone),
    _field(
      'whatsapp',
      Icons.chat_outlined,
      optional: true,
      keyboard: TextInputType.phone,
    ),
  ];
}
