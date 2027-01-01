import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'onboarding_api.dart';
import 'onboarding_logo.dart';
import 'onboarding_options.dart';
import 'onboarding_text.dart';

/// Short-lived field builder. The flow owns editing controllers and form state.
/// [context] must be under the V3.1 work theme.
class OnboardingFields {
  const OnboardingFields(this.context, this.choices, this.controller, this.busy, {required this.gap});
  final BuildContext context;
  final OnboardingOptions choices;
  final TextEditingController Function(String) controller;
  final bool busy;

  /// Space between two blocks of the step.
  final double gap;
  String text(String key) => onboardingText(context, key);

  Widget _field(
    String key, {
    String? label,
    bool optional = false,
    bool marked = false,
    int? limit,
    int? cap,
    int lines = 1,
    bool counter = false,
    TextInputType? keyboard,
    List<TextInputFormatter>? formatters,
    String? hintKey,
  }) {
    final input = controller(key);
    return Padding(
      padding: EdgeInsets.only(bottom: gap),
      child: FormField<String>(
        validator: (_) => !optional && input.text.trim().isEmpty ? text('required') : null,
        builder: (field) => ValueListenableBuilder<TextEditingValue>(
          valueListenable: input,
          builder: (context, value, _) => ZV31Input(
            fieldKey: ValueKey(key),
            label: '${label ?? text(key)}${marked ? ' (${text('optional')})' : ''}',
            hint: text(hintKey ?? '${key}Hint'),
            controller: input,
            enabled: !busy,
            maxLines: lines,
            maxLength: limit,
            keyboardType: keyboard,
            inputFormatters: [...?formatters, if (cap != null) LengthLimitingTextInputFormatter(cap)],
            errorText: field.errorText,
            helper: counter ? '${value.text.characters.length}/$limit' : null,
          ),
        ),
      ),
    );
  }

  /// A required choice from the server catalogue: a row that opens a sheet.
  Widget _picker(String key, String options, String? value, ValueChanged<String?> change) {
    final entries = choices.items(options);
    return Padding(
      padding: EdgeInsets.only(bottom: gap),
      child: FormField<String>(
        initialValue: entries.any((item) => item['slug'] == value) ? value : null,
        validator: (value) => value == null ? text('required') : null,
        builder: (field) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ZV31ListRow(
              key: Key('pick-$key'),
              title: text(key),
              subtitle: field.value == null ? text('${key}Hint') : choices.label(options, field.value),
              onTap: busy
                  ? null
                  : () async {
                      final chosen = await showZV31Sheet<String>(
                        context,
                        header: ZV31SheetHeader(title: text(key), closeLabel: text('close')),
                        children: (sheet) => [
                          for (final entry in entries)
                            ZV31ChoiceRow(
                              title: choices.nameOf(entry),
                              radio: true,
                              selected: entry['slug'] == field.value,
                              onTap: () => Navigator.of(sheet).pop(entry['slug'] as String),
                            ),
                        ],
                      );
                      if (chosen == null || !field.mounted) return;
                      field.didChange(chosen);
                      change(chosen);
                    },
            ),
            if (field.hasError)
              Text(field.errorText!, style: ZV31Text.caption.copyWith(color: ZV31.of(field.context).dangerFg)),
          ],
        ),
      ),
    );
  }

  List<Widget> representative() => [
    _field('lastName', cap: 80),
    _field('firstName', cap: 80),
    _field('patronymic', optional: true, marked: true, cap: 80),
    _field('email', optional: true, cap: 254, keyboard: TextInputType.emailAddress),
    _field('position', optional: true, cap: 120),
  ];

  /// The bottom zone of the first step above «Продолжить»: the consent, and the documents it refers to.
  List<Widget> consent({
    required OnboardingData? policy,
    required bool accepted,
    required ValueChanged<bool> onConsent,
    required VoidCallback refresh,
    required ValueChanged<String> openDocument,
  }) {
    final z = ZV31.of(context);
    Widget link(String key, String url) => TextButton(
      style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(48, 32), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
      onPressed: () => openDocument(url),
      child: Text(text(key), style: ZV31Text.captionStrong.copyWith(color: z.primary)),
    );
    if (policy == null) {
      return [
        Text(text('policy_required'), style: ZV31Text.caption.copyWith(color: z.ink)),
        TextButton(onPressed: busy ? null : refresh, child: Text(text('retry'))),
      ];
    }
    return [
      if (policy['testOnly'] == true) Text(text('testPolicy'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      MergeSemantics(
        child: InkWell(
          key: const Key('consent'),
          onTap: busy ? null : () => onConsent(!accepted),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              spacing: 8,
              children: [
                // The frame's 24 px box in its 48 px target.
                SizedBox.square(
                  dimension: 48,
                  child: Transform.scale(
                    scale: 4 / 3,
                    child: Checkbox(
                      value: accepted,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                      onChanged: busy ? null : (value) => onConsent(value == true),
                    ),
                  ),
                ),
                Expanded(child: Text(text('accept'), style: ZV31Text.caption.copyWith(color: z.ink))),
              ],
            ),
          ),
        ),
      ),
      if (policy['testOnly'] != true)
        Wrap(
          spacing: 16,
          children: [link('terms', policy['termsUrl'] as String), link('privacy', policy['privacyUrl'] as String)],
        ),
    ];
  }

  List<Widget> company({
    required String legalForm,
    required String? sector,
    required ValueChanged<String> onForm,
    required ValueChanged<String?> onSector,
  }) => [
    Text(text('legalForm'), style: ZV31Text.label.copyWith(color: ZV31.of(context).ink)),
    const SizedBox(height: 4),
    Padding(
      padding: EdgeInsets.only(bottom: gap),
      child: ZV31Segmented<String>(
        segments: {'LLP': text('LLP'), 'SOLE_TRADER': text('SOLE_TRADER')},
        selected: legalForm,
        onSelected: (form) {
          if (!busy) onForm(form);
        },
      ),
    ),
    _field(
      'registrationNumber',
      label: text(legalForm == 'LLP' ? 'bin' : 'iinBin'),
      hintKey: legalForm == 'LLP' ? 'binHint' : 'iinBinHint',
      keyboard: TextInputType.number,
      limit: 12,
      formatters: [FilteringTextInputFormatter.digitsOnly],
    ),
    _field('officialName', cap: 120),
    _picker('sector', 'sectors', sector, onSector),
  ];

  Widget _logo(String? url, VoidCallback choose, VoidCallback remove) {
    final row = ZV31ListRow(
      key: url == null ? const Key('logo-add') : null,
      title: text('logo'),
      subtitle: url == null ? text('upload') : null,
      icon: url == null ? ZV31Glyph.camera : null,
      leading: url == null ? null : OnboardingLogo(url),
      onTap: url == null && !busy ? choose : null,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: gap),
      child: url == null
          ? row
          : Row(
              children: [
                Expanded(child: row),
                TextButton(onPressed: busy ? null : remove, child: Text(text('remove'))),
              ],
            ),
    );
  }

  List<Widget> profile({
    required String? logoUrl,
    required String? city,
    required ValueChanged<String?> onCity,
    required VoidCallback chooseLogo,
    required VoidCallback deleteLogo,
  }) => [
    _logo(logoUrl, chooseLogo, deleteLogo),
    _field('tradeName', cap: 120),
    _picker('city', 'cities', city, onCity),
    _field('address', cap: 240),
    _field('phone', keyboard: TextInputType.phone),
    _field('whatsapp', optional: true, marked: true, keyboard: TextInputType.phone),
    _field('description', lines: 3, limit: 300, counter: true),
  ];
}
