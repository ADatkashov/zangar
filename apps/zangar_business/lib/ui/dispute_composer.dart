import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_colors.dart';
import 'strings.dart';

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
    final colors = ZangarColors.of(context);
    final s = Strings.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.md),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.outline.withValues(alpha: 0.5))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (draftCount > 0) ...[
            SizedBox(
              height: 60,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: draftCount,
                separatorBuilder: (_, _) => const SizedBox(width: ZSpace.sm),
                itemBuilder: draftBuilder,
              ),
            ),
            const SizedBox(height: ZSpace.sm),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton(
                key: const Key('dispute-attach-photo'),
                tooltip: s['svcPhotosAdd'],
                onPressed: sending ? null : onAttach,
                icon: const Icon(Icons.attach_file, color: BizColors.brand),
              ),
              Expanded(
                child: TextField(
                  key: const Key('dispute-composer-input'),
                  controller: controller,
                  focusNode: focus,
                  maxLength: 1000,
                  minLines: 1,
                  maxLines: 4,
                  decoration: InputDecoration(hintText: s['disputeMessageHint']),
                ),
              ),
              const SizedBox(width: ZSpace.sm),
              Flexible(
                fit: FlexFit.loose,
                child: FilledButton(
                  key: const Key('dispute-send'),
                  onPressed: sending ? null : onSend,
                  style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  child: sending
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(s['disputeSend']),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
