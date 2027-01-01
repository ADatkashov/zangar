import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../disputes/models.dart';
import '../support/support_sla_api.dart';
import 'dispute_v31.dart';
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
  final span = abs >= 120 ? '${abs ~/ 60} ${s['supHourAbbr']}' : '$abs ${s['supMinAbbr']}';
  return m < 0 || i.overdue ? '${s['supOverdueBy']} $span' : '$span ${s['supLeft']}';
}

/// The SLA state of a request as a `V3/StatusTag`; an answered one has no deadline left.
Widget supportSlaTag(Strings s, SupportQueueItem i, {Key? textKey}) {
  final text = slaText(s, i);
  if (text == null) {
    return V31Tag(label: s['supStAnswered'], icon: Icons.check_circle_outline, tone: V31Tone.success);
  }
  final overdue = i.overdue || (i.minutesLeft ?? 0) < 0;
  final tone = overdue
      ? V31Tone.danger
      : (i.minutesLeft ?? 0) < 60
      ? V31Tone.warning
      : V31Tone.neutral;
  return V31Tag(label: text, icon: overdue ? Icons.error_outline : Icons.schedule, tone: tone, textKey: textKey);
}

/// Priority and assignee of one support request (slot 075). Writes need DISPUTES_RESOLVE; the server decides anyway, so a
/// 403 is shown as «no permission». Operators can assign to themselves or unassign: there is no operator picker in the
/// contract of this screen.
class SupportTriageCard extends StatefulWidget {
  const SupportTriageCard({super.key, required this.item, required this.api, this.onChanged, this.showSla = true});

  /// False where the SLA state already heads the record.
  final bool showSla;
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
  Widget build(BuildContext context) => v31Scope(_card);

  Widget _card(BuildContext context) {
    final s = Strings.of(context);
    final canWrite = AccessScope.can(context, Perm.disputesResolve);
    final me = AccessScope.subject(context);
    final mine = me != null && _item.assigneeSubject == me;
    final sla = slaText(s, _item);
    final muted = ZV31Text.body.copyWith(color: ZV31.of(context).inkMuted);
    return Column(
      key: const Key('support-triage'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        V31Heading(s['supAssignee']),
        Text(
          _item.assigneeName ?? _item.assigneeSubject ?? s['supUnassigned'],
          key: const Key('triage-assignee'),
          style: muted,
        ),
        if (widget.showSla && sla != null) ...[
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: supportSlaTag(s, _item, textKey: const Key('triage-sla')),
          ),
        ],
        if (canWrite) ...[
          const SizedBox(height: 8),
          if (me != null && !mine)
            OutlinedButton.icon(
              key: const Key('assign-me'),
              onPressed: _busy ? null : () => _run(() => widget.api.assign(_item.id, me)),
              icon: const Icon(Icons.person_outline, size: 20),
              label: Text(s['supAssignMe']),
            ),
          if (_item.assigneeSubject != null)
            TextButton(
              key: const Key('unassign'),
              onPressed: _busy ? null : () => _run(() => widget.api.assign(_item.id, null)),
              child: Text(s['supUnassign']),
            ),
        ],
        const SizedBox(height: 12),
        V31Heading(s['supPriority']),
        const SizedBox(height: 4),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (final p in const ['high', 'medium', 'low'])
              V31Choice(
                key: Key('priority-$p'),
                label: priorityLabel(s, p),
                dense: true,
                selected: _item.priority == p,
                onSelected: !canWrite || _busy
                    ? null
                    : (_) {
                        if (_item.priority != p) _run(() => widget.api.setPriority(_item.id, p));
                      },
              ),
          ],
        ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_message!, key: const Key('triage-message'), style: muted),
          ),
      ],
    );
  }
}
