import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../state/chat_controller.dart';
import '../strings.dart';
import 'soft_look.dart';

/// Quick replies, the text field and the round send button.
class Composer extends StatefulWidget {
  const Composer({super.key, required this.quickReplies, required this.onSend});

  final List<String> quickReplies;

  /// Returns whether the text was taken.
  final bool Function(String text) onSend;

  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _send() {
    if (widget.onSend(_text.text)) _text.clear();
  }

  OutlineInputBorder _border(Color color) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: color));

  /// The shared soft bar. Quick replies (not in the frames) sit above it, and the counter near the limit with them.
  Widget _soft(BuildContext context) {
    final s = ChatStrings.of(context);
    final z = ZV31.of(context);
    final replies = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: 8,
        children: [
          for (final (i, reply) in widget.quickReplies.indexed)
            ActionChip(key: Key('chat-quick-$i'), label: Text(reply), onPressed: () => widget.onSend(reply)),
        ],
      ),
    );
    // The frames keep the round button neutral while there is nothing to send.
    return IconButtonTheme(
      data: IconButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.disabled) ? z.surfaceAlt : null),
        ),
      ),
      child: ValueListenableBuilder(
        valueListenable: _text,
        builder: (context, value, _) => ZV31Composer(
          soft: true,
          controller: _text,
          hint: s['hint'],
          sendLabel: s['send'],
          inputKey: const Key('chat-input'),
          sendKey: const Key('chat-send'),
          maxLength: ChatController.maxLength,
          onSend: value.text.trim().isEmpty ? null : _send,
          above: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              replies,
              if (value.text.length >= ChatController.maxLength - 100)
                Text('${value.text.length}/${ChatController.maxLength}', style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (ChatSoftLook.of(context)) return _soft(context);
    final s = ChatStrings.of(context);
    final z = ZangarColors.of(context);
    return Container(
      decoration: BoxDecoration(color: z.card, border: Border(top: BorderSide(color: z.outline))),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
              child: Row(
                children: [
                  for (final (i, reply) in widget.quickReplies.indexed)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        key: Key('chat-quick-$i'),
                        label: Text(reply),
                        labelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(color: z.primary),
                        backgroundColor: z.primaryContainer.withValues(alpha: 0.5),
                        side: BorderSide(color: z.outline),
                        shape: const StadiumBorder(),
                        onPressed: () => widget.onSend(reply),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('chat-input'),
                      controller: _text,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: ChatController.maxLength,
                      textCapitalization: TextCapitalization.sentences,
                      keyboardType: TextInputType.multiline,
                      textInputAction: TextInputAction.newline,
                      // The counter appears only when the limit is close.
                      buildCounter: (context, {required currentLength, required isFocused, required maxLength}) =>
                          currentLength < ChatController.maxLength - 100 ? null : Text('$currentLength/$maxLength'),
                      decoration: InputDecoration(
                        hintText: s['hint'],
                        fillColor: z.background,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                        border: _border(z.outline),
                        enabledBorder: _border(z.outline),
                        focusedBorder: _border(z.primary),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ValueListenableBuilder(
                    valueListenable: _text,
                    builder: (context, value, _) => IconButton.filled(
                      key: const Key('chat-send'),
                      tooltip: s['send'],
                      onPressed: value.text.trim().isEmpty ? null : _send,
                      style: IconButton.styleFrom(
                        fixedSize: const Size.square(ZSpace.minTarget),
                        backgroundColor: z.primary,
                        foregroundColor: z.onPrimary,
                        disabledBackgroundColor: z.primaryContainer,
                        disabledForegroundColor: z.muted,
                      ),
                      icon: const Icon(Icons.send_rounded, size: 22),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
