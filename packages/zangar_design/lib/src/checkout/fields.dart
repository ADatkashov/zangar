import 'package:flutter/services.dart' show MaxLengthEnforcement;
import 'package:material_ui/material_ui.dart';

import '../home/home_tokens.dart';

/// Invalid-field red of the checkout reference (brighter than the theme's `danger`).
const _errorRed = Color(0xFFD92D20);

/// Section caption ("Дата и время"); [hint] is the lighter suffix of "Фото (необязательно)".
class ZCheckoutSectionTitle extends StatelessWidget {
  const ZCheckoutSectionTitle(this.title, {super.key, this.hint, this.top = 40});
  final String title;

  /// Space above the title in design units (the order form packs its sections tighter).
  final double top;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Padding(
      padding: EdgeInsets.fromLTRB(u(37), u(top), u(37), u(14)),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: title,
              style: zHomeText(
                size: u(33),
                weight: FontWeight.w800,
                color: c.ink,
                height: 1.2,
              ),
            ),
            if (hint != null)
              TextSpan(
                text: ' $hint',
                style: zHomeText(size: u(28), color: c.hint, height: 1.2),
              ),
          ],
        ),
      ),
    );
  }
}

/// A tappable field with a leading icon, a value and a chevron (date, time, address).
class ZPickerField extends StatelessWidget {
  const ZPickerField({
    super.key,
    required this.icon,
    required this.text,
    required this.onTap,
    this.placeholder = false,
    this.errorText,
    this.semanticsLabel,
  });
  final IconData icon;
  final String text;

  /// Shows [text] in the hint colour (nothing chosen yet).
  final bool placeholder;
  final VoidCallback? onTap;
  final String? errorText;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final error = errorText != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          label: semanticsLabel ?? text,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(u(26)),
              onTap: onTap,
              child: Ink(
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(u(26)),
                  border: Border.all(
                    color: error ? _errorRed : c.cardBorder,
                    width: error ? 1.6 : 1.2,
                  ),
                ),
                child: Container(
                  constraints: BoxConstraints(minHeight: u(89)),
                  padding: EdgeInsets.symmetric(
                    horizontal: u(26),
                    vertical: u(14),
                  ),
                  child: Row(
                    children: [
                      Icon(icon, size: u(46), color: c.icon),
                      SizedBox(width: u(20)),
                      Expanded(
                        child: Text(
                          text,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: zHomeText(
                            size: u(28),
                            weight: FontWeight.w600,
                            color: placeholder ? c.hint : c.ink,
                            height: 1.2,
                          ),
                        ),
                      ),
                      SizedBox(width: u(10)),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: u(46),
                        color: c.ink,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (error)
          Padding(
            padding: EdgeInsets.only(top: u(8), left: u(8)),
            child: Text(
              errorText!,
              style: zHomeText(
                size: u(23),
                weight: FontWeight.w600,
                color: _errorRed,
                height: 1.2,
              ),
            ),
          ),
      ],
    );
  }
}

/// Multi-line text field with a live "n / max" counter.
class ZCheckoutTextArea extends StatelessWidget {
  const ZCheckoutTextArea({
    super.key,
    required this.controller,
    required this.maxLength,
    required this.hint,
    this.errorText,
    this.onChanged,
    this.focusNode,
    this.minLines = 3,
  });
  final TextEditingController controller;
  final int maxLength;
  final String hint;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final FocusNode? focusNode;
  final int minLines;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final error = errorText != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: EdgeInsets.fromLTRB(u(30), u(22), u(30), u(16)),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(u(28)),
            border: Border.all(
              color: error ? _errorRed : c.cardBorder,
              width: error ? 1.6 : 1.2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('checkout-description'),
                controller: controller,
                focusNode: focusNode,
                minLines: minLines,
                maxLines: 6,
                maxLength: maxLength,
                maxLengthEnforcement: MaxLengthEnforcement.enforced,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                onChanged: onChanged,
                style: zHomeText(size: u(28), color: c.ink, height: 1.3),
                cursorColor: c.accent,
                decoration: InputDecoration(
                  isCollapsed: true,
                  filled: false,
                  // All states borderless: the card around the field is the border (reference). The theme's
                  // outline otherwise shows through as an inner box.
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  counterText: '',
                  hintText: hint,
                  hintStyle: zHomeText(
                    size: u(28),
                    color: c.hint.withValues(alpha: 0.7),
                    height: 1.3,
                  ),
                ),
              ),
              SizedBox(height: u(10)),
              Align(
                alignment: Alignment.centerRight,
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: controller,
                  builder: (_, v, _) => Text(
                    '${v.text.characters.length} / $maxLength',
                    key: const Key('checkout-counter'),
                    style: zHomeText(size: u(24), color: c.hint, height: 1.2),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (error)
          Padding(
            padding: EdgeInsets.only(top: u(8), left: u(8)),
            child: Text(
              errorText!,
              style: zHomeText(
                size: u(23),
                weight: FontWeight.w600,
                color: _errorRed,
                height: 1.2,
              ),
            ),
          ),
      ],
    );
  }
}
