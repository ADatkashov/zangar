import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/work_report.dart';
import 'biz_colors.dart';
import 'order_surface.dart';
import 'strings.dart';
import 'work_report_controller.dart';


/// «Этапы работ» (ref 24): the stages the server stored, with the done count, a vertical timeline and, while the order is being
/// executed, the actions that move a stage forward or add one. Shown only when there is something to show or to add.
class WorkStagesCard extends StatelessWidget {
  const WorkStagesCard({super.key, required this.controller, required this.writable});
  final WorkReportController controller;

  /// The order is in execution (accepted .. in progress): stages may be added and advanced.
  final bool writable;

  static const maxStages = 12;

  Future<void> _add(BuildContext context) async {
    final s = Strings.of(context);
    final title = await showDialog<String>(
      context: context,
      builder: (_) => _TitleDialog(title: s['workStageAdd'], hint: s['workStageTitleHint'], save: s['save'], cancel: s['cancel']),
    );
    if (title != null && title.trim().isNotEmpty) await controller.addStage(title.trim());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: controller, builder: (context, _) => _card(context));

  Widget _card(BuildContext context) {
    final report = controller.report;
    if (report == null || (report.stages.isEmpty && !writable)) return const SizedBox.shrink();
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final stages = report.stages;
    final count = s['workStagesCount'].replaceAll('{done}', '${report.doneCount}').replaceAll('{total}', '${stages.length}');
    return Padding(
      padding: const EdgeInsets.only(top: ZSpace.md),
      child: OrderSurface(
      key: const Key('work-stages-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(child: Text(s['workStagesTitle'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
            if (stages.isNotEmpty) Text(count, key: const Key('work-stages-count'), style: t.bodyMedium?.copyWith(color: z.muted)),
          ]),
          const SizedBox(height: ZSpace.sm),
          Divider(height: 1, color: z.outline.withValues(alpha: 0.5)),
          const SizedBox(height: ZSpace.xs),
          if (stages.isEmpty) Padding(
            padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
            child: Text(s['workStagesEmpty'], key: const Key('work-stages-empty'), style: t.bodyMedium?.copyWith(color: z.muted)),
          ),
          for (var i = 0; i < stages.length; i++)
            _StageRow(
              key: Key('stage-${stages[i].id}'),
              stage: stages[i],
              first: i == 0,
              last: i == stages.length - 1,
              action: writable && stages[i].status != StageStatus.done && !controller.busy ? () => controller.advance(stages[i]) : null,
            ),
          if (writable && stages.length < maxStages)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const Key('work-stage-add'),
                onPressed: controller.busy ? null : () => _add(context),
                icon: const Icon(Icons.add, size: 20),
                label: Text(s['workStageAdd']),
              ),
            ),
          if (controller.errorKey != null)
            Padding(
              padding: const EdgeInsets.only(top: ZSpace.xs),
              child: Text(s[controller.errorKey!], key: const Key('work-report-error'), style: t.bodyMedium?.copyWith(color: z.danger, fontWeight: FontWeight.w600)),
            ),
        ],
      ),
    ));
  }
}

class _StageRow extends StatelessWidget {
  const _StageRow({super.key, required this.stage, required this.first, required this.last, required this.action});
  final WorkStage stage;
  final bool first, last;
  final VoidCallback? action;

  static String _hhmm(DateTime? d) => d == null ? '' : '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final active = stage.status == StageStatus.inProgress;
    final done = stage.status == StageStatus.done;
    // Reference nodes: done = filled check, active = thin ring around a dot, pending = empty ring; a thin line joins them.
    final ring = done || active ? BizColors.brand : z.outline;
    final node = Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: done ? BizColors.brand : z.card, border: Border.all(color: ring, width: 2)),
      child: done
          ? const Icon(Icons.check, size: 16, color: Colors.white)
          : active
          ? Container(width: 12, height: 12, decoration: const BoxDecoration(shape: BoxShape.circle, color: BizColors.brand))
          : null,
    );
    final line = Expanded(child: Container(width: 2, color: BizColors.brand.withValues(alpha: done ? 0.55 : 0.25)));
    final gap = Expanded(child: Container(width: 2));
    final time = done ? _hhmm(stage.doneAt) : '';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: ZSpace.xs),
      decoration: active ? BoxDecoration(color: dark ? BizColors.brandSurfaceDark : const Color(0xFFE9E0FF), borderRadius: BorderRadius.circular(14)) : null,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(width: 26, child: Column(children: [first ? gap : line, node, last ? gap : line])),
          const SizedBox(width: ZSpace.md),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
              child: Row(children: [
                Expanded(child: Text(stage.title, style: t.bodyLarge?.copyWith(fontWeight: active ? FontWeight.w700 : null))),
                if (time.isNotEmpty) Text(time, style: t.bodyMedium?.copyWith(color: z.muted)),
                if (action != null)
                  TextButton(
                    key: Key('stage-action-${stage.id}'),
                    onPressed: action,
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm)),
                    child: Text(active ? s['workStageFinish'] : s['workStageStart']),
                  ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// The stage-title dialog: one text field (≤80 characters).
class _TitleDialog extends StatefulWidget {
  const _TitleDialog({required this.title, required this.hint, required this.save, required this.cancel});
  final String title, hint, save, cancel;

  @override
  State<_TitleDialog> createState() => _TitleDialogState();
}

class _TitleDialogState extends State<_TitleDialog> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const Key('work-stage-dialog'),
    title: Text(widget.title),
    content: TextField(key: const Key('work-stage-field'), controller: _c, autofocus: true, maxLength: 80, decoration: InputDecoration(hintText: widget.hint)),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(widget.cancel)),
      FilledButton(key: const Key('work-stage-save'), onPressed: () => Navigator.pop(context, _c.text), child: Text(widget.save)),
    ],
  );
}
