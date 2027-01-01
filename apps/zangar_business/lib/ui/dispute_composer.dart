import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';
import 'v31_company_kit.dart';

/// The reply form pinned under the thread: attached photos, the message, then «Фото» and «Отправить».
class DisputeComposer extends StatelessWidget {
  const DisputeComposer({
    super.key,
    required this.controller,
    required this.focus,
    required this.draftCount,
    required this.draftBuilder,
    required this.sending,
    required this.onAttach,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final int draftCount;
  final IndexedWidgetBuilder draftBuilder;
  final bool sending;
  final VoidCallback onAttach;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final s = Strings.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        V31FieldLabel(s['disputeMessageLabel']),
        if (draftCount > 0) ...[
          SizedBox(
            height: 60,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: draftCount,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: draftBuilder,
            ),
          ),
          const SizedBox(height: 8),
        ],
        TextField(
          key: const Key('dispute-composer-input'),
          controller: controller,
          focusNode: focus,
          maxLength: 1000,
          minLines: 1,
          maxLines: 4,
          decoration: InputDecoration(hintText: s['disputeMessageHint'], counterText: ''),
        ),
        const SizedBox(height: 8),
        V31StatPair(
          OutlinedButton.icon(
            key: const Key('dispute-attach-photo'),
            onPressed: sending ? null : onAttach,
            style: OutlinedButton.styleFrom(foregroundColor: z.ink, minimumSize: const Size.fromHeight(48)),
            icon: const Icon(Icons.upload_outlined),
            label: Text(s['disputeAttach'], textAlign: TextAlign.center),
          ),
          FilledButton.icon(
            key: const Key('dispute-send'),
            onPressed: sending ? null : onSend,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            icon: sending
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send_outlined),
            label: Text(s['disputeSend'], textAlign: TextAlign.center),
          ),
        ),
      ],
    );
  }
}
