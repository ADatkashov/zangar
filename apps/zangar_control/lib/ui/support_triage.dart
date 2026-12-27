import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../disputes/models.dart';
import '../support/support_sla_api.dart';
import 'strings.dart';

String priorityLabel(Strings s, String p) => switch (p) {
  'high' => s['supPrHigh'],
  'low' => s['supPrLow'],
  _ => s['supPrMedium'],
};

ZStatusKind priorityKind(String p) => switch (p) {
  'high' => ZStatusKind.danger,
  'low' => ZStatusKind.neutral,
  _ => ZStatusKind.pending,
};

/// «12 мин осталось» / «просрочено на 2 ч»; null for answered requests (no deadline to watch).
String? slaText(Strings s, SupportQueueItem i) {
  final m = i.minutesLeft;
  if (m == null) return null;
  final abs = m.abs();
  final span = abs >= 120
      ? '${abs ~/ 60} ${s['supHourAbbr']}'
      : '$abs ${s['supMinAbbr']}';
  return m < 0 || i.overdue
      ? '${s['supOverdueBy']} $span'
      : '$span ${s['supLeft']}';
}

/// Priority and assignee of one support request (slot 075). Writes need DISPUTES_RESOLVE; the server decides anyway, so a
/// 403 is shown as «no permission». Operators can assign to themselves or unassign: there is no operator picker in the
/// contract of this screen.
class SupportTriageCard extends StatefulWidget {
  const SupportTriageCard({
    super.key,
    required this.item,
    required this.api,
    this.onChanged,
  });
  final SupportQueueItem item;
  final SupportSlaApi api;
  final ValueChanged<SupportQueueItem>? onChanged;

  @override
  State<SupportTriageCard> createState() => _SupportTriageCardState();
}

class _SupportTriageCardState extends State<SupportTriageCard> {
  late SupportQueueItem _item = widget.item;
  bool _busy = false;
  String? _message;

  Future<void> _run(Future<SupportQueueItem> Function() action) async {
    if (_busy) return;
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final next = await action();
      if (!mounted) return;
      setState(() => _item = next);
      widget.onChanged?.call(next);
      _message = s['supSavedOk'];
    } on ControlApiException catch (e) {
      if (mounted) {
        _message = e.forbidden ? s['supNoPerm'] : s['supActionFailed'];
      }
    } catch (_) {
      if (mounted) _message = s['supActionFailed'];
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final canWrite = AccessScope.can(context, Perm.disputesResolve);
    final me = AccessScope.subject(context);
    final mine = me != null && _item.assigneeSubject == me;
    final sla = slaText(s, _item);
    return ZCard(
      key: const Key('support-triage'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['supThSla'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          if (sla != null)
            Text(
              sla,
              key: const Key('triage-sla'),
              style: t.bodyMedium?.copyWith(
                color: _item.overdue ? z.danger : z.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          const SizedBox(height: ZSpace.sm),
          Text(s['supPriority'], style: t.bodySmall?.copyWith(color: z.muted)),
          const SizedBox(height: ZSpace.xs),
          Wrap(
            spacing: ZSpace.xs,
            children: [
              for (final p in const ['high', 'medium', 'low'])
                ChoiceChip(
                  key: Key('priority-$p'),
                  label: Text(priorityLabel(s, p)),
                  selected: _item.priority == p,
                  onSelected: !canWrite || _busy || _item.priority == p
                      ? null
                      : (_) => _run(() => widget.api.setPriority(_item.id, p)),
                ),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          Text(s['supAssignee'], style: t.bodySmall?.copyWith(color: z.muted)),
          Text(
            _item.assigneeName ??
                (_item.assigneeSubject == null
                    ? s['supUnassigned']
                    : _item.assigneeSubject!),
            key: const Key('triage-assignee'),
            style: t.bodyLarge,
          ),
          if (canWrite) ...[
            const SizedBox(height: ZSpace.xs),
            Wrap(
              spacing: ZSpace.xs,
              children: [
                if (me != null && !mine)
                  OutlinedButton(
                    key: const Key('assign-me'),
                    onPressed: _busy
                        ? null
                        : () => _run(() => widget.api.assign(_item.id, me)),
                    child: Text(s['supAssignMe']),
                  ),
                if (_item.assigneeSubject != null)
                  TextButton(
                    key: const Key('unassign'),
                    onPressed: _busy
                        ? null
                        : () => _run(() => widget.api.assign(_item.id, null)),
                    child: Text(s['supUnassign']),
                  ),
              ],
            ),
          ],
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: ZSpace.xs),
              child: Text(
                _message!,
                key: const Key('triage-message'),
                style: t.bodySmall?.copyWith(color: z.muted),
              ),
            ),
        ],
      ),
    );
  }
}
