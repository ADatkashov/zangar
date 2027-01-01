import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.g.dart';
import 'v31_icons.dart';
import 'v31_theme.dart';

/// `V3/Input`: a labelled field. An error colours the label, border and icon and shows the message under the field.
/// [onTap] with [readOnly] makes it open a picker; [maxLines] above 1 makes a text area.
class ZV31Input extends StatelessWidget {
  const ZV31Input({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.helper,
    this.errorText,
    this.icon,
    this.enabled = true,
    this.readOnly = false,
    this.onTap,
    this.onChanged,
    this.maxLines = 1,
    this.maxLength,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.inputFormatters,
    this.obscureText = false,
    this.fieldKey,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final String? helper;
  final String? errorText;
  final ZV31Glyph? icon;
  final bool enabled;
  final bool readOnly;
  final VoidCallback? onTap;
  final ValueChanged<String>? onChanged;
  final int maxLines;
  final int? maxLength;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final bool obscureText;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final error = errorText != null;
    final note = errorText ?? helper;
    final muted = error ? z.dangerFg : z.inkMuted;
    final errorBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(z.radiusControl),
      borderSide: BorderSide(color: z.dangerFg, width: 2),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        ExcludeSemantics(
          child: Text(label, style: ZV31Text.captionStrong.copyWith(color: muted)),
        ),
        Semantics(
          label: label,
          child: TextField(
            key: fieldKey,
            controller: controller,
            enabled: enabled,
            readOnly: readOnly,
            onTap: onTap,
            onChanged: onChanged,
            minLines: maxLines > 1 ? 3 : 1,
            maxLines: maxLines,
            maxLength: maxLength,
            keyboardType: keyboardType,
            textInputAction: textInputAction,
            autofillHints: autofillHints,
            inputFormatters: inputFormatters,
            obscureText: obscureText,
            style: ZV31Text.bodyStrong.copyWith(color: enabled ? z.ink : z.disabledInk),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: ZV31Text.body.copyWith(color: enabled ? z.inkMuted : z.disabledInk),
              fillColor: enabled ? z.surface : z.disabledBg,
              counterText: '',
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
              enabledBorder: error ? errorBorder : null,
              focusedBorder: error ? errorBorder : null,
              suffixIcon: icon == null
                  ? null
                  : Padding(
                      padding: const EdgeInsets.only(left: 12, right: 16),
                      child: ZV31Icon(icon!, size: 20, color: muted),
                    ),
              suffixIconConstraints: const BoxConstraints(),
            ),
          ),
        ),
        if (note != null)
          Semantics(
            liveRegion: error,
            child: Text(note, style: ZV31Text.caption.copyWith(color: muted)),
          ),
      ],
    );
  }
}

/// `V3/Toggle` in a row: the whole row switches it. A null [onChanged] makes it read-only.
class ZV31ToggleRow extends StatelessWidget {
  const ZV31ToggleRow({super.key, required this.title, this.subtitle, required this.value, required this.onChanged});

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final on = onChanged != null;
    return MergeSemantics(
      child: InkWell(
        onTap: on ? () => onChanged!(!value) : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                      if (subtitle != null) Text(subtitle!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                    ],
                  ),
                ),
                Switch(
                  value: value,
                  onChanged: onChanged,
                  trackColor: WidgetStateProperty.resolveWith((s) {
                    if (s.contains(WidgetState.disabled)) return z.disabledBg;
                    return s.contains(WidgetState.selected) ? z.primary : z.surfaceAlt;
                  }),
                  thumbColor: WidgetStateProperty.resolveWith((s) {
                    if (s.contains(WidgetState.disabled)) return z.inkMuted;
                    return s.contains(WidgetState.selected) ? z.onPrimary : z.controlBorder;
                  }),
                  trackOutlineColor: WidgetStateProperty.resolveWith((s) {
                    if (s.contains(WidgetState.disabled)) return z.inkMuted;
                    return s.contains(WidgetState.selected) ? z.primary : z.controlBorder;
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
