import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_colors.dart';
import 'order_surface.dart';
import 'strings.dart';
import 'work_report_controller.dart';

/// «Комментарий мастера» (ref 24): document icon, heading and the comment the server holds. While the order is executed the company can
/// write or replace it; afterwards the card only shows an existing comment (never an invented one).
class MasterCommentCard extends StatelessWidget {
  const MasterCommentCard({super.key, required this.controller, required this.writable});
  final WorkReportController controller;
  final bool writable;

  Future<void> _edit(BuildContext context, String current) async {
    final s = Strings.of(context);
    final text = await showDialog<String>(
      context: context,
      builder: (_) => _CommentDialog(initial: current, title: s['masterCommentTitle'], hint: s['masterCommentHint'], save: s['save'], cancel: s['cancel']),
    );
    if (text != null && text.trim().isNotEmpty && text.trim() != current) await controller.saveComment(text);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: controller, builder: (context, _) => _card(context));

  Widget _card(BuildContext context) {
    final report = controller.report;
    final note = report?.note;
    if (report == null || (note == null && !writable)) return const SizedBox.shrink();
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final text = note?.comment ?? '';
    return Padding(
      padding: const EdgeInsets.only(top: ZSpace.md),
      child: OrderSurface(
      key: const Key('master-comment-card'),
      child: InkWell(
        key: const Key('master-comment-edit'),
        borderRadius: BorderRadius.circular(12),
        onTap: writable && !controller.busy ? () => _edit(context, text) : null,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.description_outlined, color: BizColors.brand, size: 30),
          const SizedBox(width: ZSpace.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s['masterCommentTitle'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: ZSpace.xs),
              Text(
                text.isEmpty ? s['masterCommentAdd'] : text,
                key: const Key('master-comment-text'),
                style: t.bodyMedium?.copyWith(color: text.isEmpty ? BizColors.brand : z.muted, fontWeight: text.isEmpty ? FontWeight.w600 : null),
              ),
              if (note != null && note.byBusiness)
                Padding(padding: const EdgeInsets.only(top: ZSpace.xs), child: Text(s['masterCommentByCompany'], style: t.bodySmall?.copyWith(color: z.muted))),
            ]),
          ),
          if (writable && text.isNotEmpty) Icon(Icons.edit_outlined, size: 20, color: z.muted),
        ]),
      ),
    ));
  }
}

class _CommentDialog extends StatefulWidget {
  const _CommentDialog({required this.initial, required this.title, required this.hint, required this.save, required this.cancel});
  final String initial, title, hint, save, cancel;

  @override
  State<_CommentDialog> createState() => _CommentDialogState();
}

class _CommentDialogState extends State<_CommentDialog> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const Key('master-comment-dialog'),
    title: Text(widget.title),
    content: TextField(key: const Key('master-comment-field'), controller: _c, autofocus: true, maxLength: 500, minLines: 3, maxLines: 6, decoration: InputDecoration(hintText: widget.hint)),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(widget.cancel)),
      FilledButton(key: const Key('master-comment-save'), onPressed: () => Navigator.pop(context, _c.text), child: Text(widget.save)),
    ],
  );
}
