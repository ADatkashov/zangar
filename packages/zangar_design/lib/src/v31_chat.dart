import 'package:material_ui/material_ui.dart';

import 'tokens.g.dart';
import 'v31_icons.dart';
import 'v31_theme.dart';

/// `V3/ChatBubble` Style: Solid (Pro) is primary against the alternate surface; Soft (Client) is the soft
/// primary against a white card with a shadow.
enum ZV31BubbleStyle { solid, soft }

/// `V3/ChatBubble`: own messages at the end, the other side at the start, coloured by [style]. [attachments] (photo thumbnails) sit between the text and the [meta] line. Screen readers get
/// author, meta and text as one node; the attachments stay reachable on their own.
class ZV31ChatBubble extends StatelessWidget {
  const ZV31ChatBubble({
    super.key,
    required this.text,
    required this.meta,
    required this.own,
    this.author,
    this.attachments,
    this.style = ZV31BubbleStyle.solid,
  });

  final ZV31BubbleStyle style;

  final String text;

  /// Time, or whatever the server gives about the message.
  final String meta;
  final bool own;
  final String? author;
  final Widget? attachments;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final soft = style == ZV31BubbleStyle.soft;
    final onOwn = soft ? z.onPrimarySoft : z.onPrimary;
    final ink = own ? onOwn : z.ink;
    final muted = own ? onOwn : z.inkMuted;
    final fill = own ? (soft ? z.primarySoft : z.primary) : (soft ? z.surface : z.surfaceAlt);
    return Align(
      alignment: own ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 300),
        child: Semantics(
          container: true,
          label: [?author, meta, if (text.isNotEmpty) text].join(', '),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(z.radiusCard),
              boxShadow: soft && !own ? ZV31.cardShadow : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                if (author != null)
                  ExcludeSemantics(
                    child: Text(author!, style: ZV31Text.label.copyWith(color: ink)),
                  ),
                if (text.isNotEmpty)
                  ExcludeSemantics(
                    child: Text(text, style: ZV31Text.body.copyWith(color: ink)),
                  ),
                ?attachments,
                ExcludeSemantics(
                  child: Text(meta, style: ZV31Text.caption.copyWith(color: muted)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The message bar under a thread: optional [leading] buttons (attach), a growing field and the send button.
/// [soft] is the Client frames' bar: a lifted surface and a round neutral send button with the paper plane
/// (frame 127:104182). [above] holds draft attachments. Put it in `Scaffold.body` under the list so it rides above the keyboard.
class ZV31Composer extends StatelessWidget {
  const ZV31Composer({
    super.key,
    required this.controller,
    required this.hint,
    required this.sendLabel,
    required this.onSend,
    this.sending = false,
    this.leading = const [],
    this.above,
    this.errorText,
    this.maxLength,
    this.onChanged,
    this.inputKey,
    this.sendKey,
    this.soft = false,
  });

  final bool soft;

  final TextEditingController controller;
  final String hint;
  final String sendLabel;

  /// Null disables the button.
  final VoidCallback? onSend;
  final bool sending;
  final List<Widget> leading;
  final Widget? above;
  final String? errorText;
  final int? maxLength;
  final ValueChanged<String>? onChanged;
  final Key? inputKey;
  final Key? sendKey;

  static const _button = Size(48, 48);

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      decoration: BoxDecoration(
        color: z.surface,
        border: soft ? null : Border(top: BorderSide(color: z.divider)),
        boxShadow: soft ? ZV31.dockShadow : null,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, 8, 12, soft ? 16 : 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              ?above,
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  ...leading,
                  if (leading.isNotEmpty) const SizedBox(width: 4),
                  Expanded(
                    child: TextField(
                      key: inputKey,
                      controller: controller,
                      maxLength: maxLength,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      style: ZV31Text.body.copyWith(color: z.ink),
                      decoration: InputDecoration(
                        hintText: hint,
                        hintStyle: ZV31Text.body.copyWith(color: z.inkMuted),
                        errorText: errorText,
                        counterText: '',
                      ),
                      onChanged: onChanged,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    key: sendKey,
                    tooltip: sendLabel,
                    style: IconButton.styleFrom(
                      backgroundColor: soft ? z.surfaceAlt : z.primary,
                      foregroundColor: soft ? z.ink : z.onPrimary,
                      minimumSize: _button,
                    ),
                    onPressed: sending ? null : onSend,
                    icon: sending
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 3))
                        : soft
                        ? ZV31Icon(ZV31Glyph.send, color: z.ink)
                        : const Icon(Icons.arrow_forward_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
