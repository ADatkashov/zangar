import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// The SMS code cells of V3.1 127:102778. The boxes are visual only. One editable field owns focus, paste, input
/// formatting, SMS autofill and the accessible value. The number of cells is the server challenge length.
class SmsCodeField extends StatelessWidget {
  const SmsCodeField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.length,
    required this.label,
    required this.error,
    required this.enabled,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final int length;
  final String label;
  final String? error;
  final bool enabled;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final digitStyle = ZV31Text.title.copyWith(color: enabled ? z.ink : z.inkMuted);
    const gap = 8.0;

    return LayoutBuilder(
      builder: (context, bounds) {
        final width = (bounds.maxWidth - gap * (length - 1)) / length;
        final scaledSize = MediaQuery.textScalerOf(context).scale(digitStyle.fontSize!);
        final showSlots = width >= 36 && scaledSize <= width - 8;
        final input = TextField(
          key: const Key('code-field'),
          controller: controller,
          focusNode: focusNode,
          enabled: enabled,
          autofocus: true,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.oneTimeCode],
          maxLength: length,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          showCursor: !showSlots,
          style: showSlots ? digitStyle.copyWith(color: Colors.transparent, letterSpacing: width + gap - scaledSize * 0.6) : digitStyle,
          decoration: showSlots
              ? const InputDecoration(
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  filled: false,
                  counterText: '',
                )
              : InputDecoration(labelText: label, counterText: '', errorText: error, errorMaxLines: 5),
          onSubmitted: onSubmitted,
        );
        if (!showSlots) return input;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                ExcludeSemantics(
                  child: ListenableBuilder(
                    listenable: Listenable.merge([controller, focusNode]),
                    builder: (context, _) => _cells(z, digitStyle, gap),
                  ),
                ),
                Positioned.fill(child: Semantics(label: label, child: input)),
              ],
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Semantics(liveRegion: true, child: Text(error!, style: ZV31Text.caption.copyWith(color: z.dangerFg))),
              ),
          ],
        );
      },
    );
  }

  Widget _cells(ZV31 z, TextStyle digitStyle, double gap) {
    final value = controller.value;
    final cursor = value.selection.isValid ? value.selection.extentOffset : value.text.length;
    return Row(
      children: [
        for (var i = 0; i < length; i++) ...[
          if (i > 0) SizedBox(width: gap),
          Expanded(child: _cell(z, digitStyle, i < value.text.length ? value.text[i] : '', enabled && focusNode.hasFocus && i == cursor.clamp(0, length - 1))),
        ],
      ],
    );
  }

  Widget _cell(ZV31 z, TextStyle digitStyle, String digit, bool focused) => Container(
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: z.surface,
          borderRadius: BorderRadius.circular(z.radiusControl),
          border: Border.all(
            width: focused ? 2 : 1,
            color: error != null
                ? z.dangerFg
                : focused
                    ? z.primary
                    : z.controlBorder,
          ),
        ),
        child: Text(digit, style: digitStyle),
      );
}
