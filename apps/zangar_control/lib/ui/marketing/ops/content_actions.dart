import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../admin/access.dart' show Perm;
import '../../../admin/access_scope.dart';
import '../../../marketing/marketing_center_api.dart';
import '../../../marketing/ops/content_api.dart';
import '../../../marketing/ops/options_api.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../localization/loc.dart';
import 'content_editor.dart';
import 'content_labels.dart';
import 'ops_dialogs.dart';
import 'ops_form.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// The steps the current status and the operator's permissions allow. A step that cannot be taken is not shown; the
/// server stays the authority. [isAuthor] hides approval of one's own item.
class ContentActions extends StatelessWidget {
  const ContentActions({
    super.key,
    required this.api,
    required this.center,
    required this.options,
    required this.item,
    required this.isAuthor,
    required this.reload,
  });
  final ContentApi api;
  final MarketingCenterApi center;
  final OptionsApi options;
  final ContentItem item;
  final bool isAuthor;
  final VoidCallback reload;

  /// The item is read again after success and after a refusal, which often means it changed.
  Future<void> _run(BuildContext context, Future<void> Function() action) async {
    await runOps(context, action);
    reload();
  }

  Future<void> _decide(BuildContext context, {required bool approve}) async {
    final l = Loc.of(context);
    final note = await opsConfirm(
      context,
      title: l[approve ? 'mct.approve' : 'mct.reject'],
      message: l[approve ? 'mct.approveBody' : 'mct.rejectBody'],
      confirmLabel: l[approve ? 'mct.approve' : 'mct.reject'],
      noteLabel: l['mct.noteOptional'],
    );
    if (note == null || !context.mounted) return;
    await _run(context, () => api.decide(item.id, item.version, approve: approve, note: note));
  }

  Future<void> _schedule(BuildContext context) async {
    final today = almatyToday();
    final current = DateTime.tryParse(item.scheduledOn ?? '');
    final picked = await showDatePicker(
      context: context,
      helpText: Loc.of(context)['mct.scheduleHelp'],
      initialDate: current != null && !current.isBefore(today) ? current : today,
      firstDate: today,
      lastDate: DateTime(today.year + 2, today.month, today.day),
    );
    if (picked == null || !context.mounted) return;
    await _run(context, () => api.schedule(item.id, item.version, isoDate(picked)));
  }

  Future<void> _archive(BuildContext context) async {
    final l = Loc.of(context);
    final ok = await opsConfirm(context, title: l['mct.archive'], message: l['mct.archiveBody'], confirmLabel: l['mct.archive'], danger: true);
    if (ok == null || !context.mounted) return;
    await _run(context, () => api.archive(item.id));
  }

  Future<void> _edit(BuildContext context) async {
    if (await openContentEditor(context, api, center, options, item: item)) reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final write = AccessScope.can(context, Perm.marketingWrite) && item.status != 'archived';
    final review = AccessScope.can(context, Perm.marketingApprove) && item.status == 'review_required';
    final complete = contentLanguages.every(item.variants.containsKey);
    final schedulable = item.status == 'approved' || item.status == 'scheduled';
    Widget button(String key, String label, VoidCallback onPressed, {bool main = false}) => main
        ? FilledButton(key: Key(key), style: inlineButton, onPressed: onPressed, child: Text(l[label]))
        : OutlinedButton(key: Key(key), style: inlineButton, onPressed: onPressed, child: Text(l[label]));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (write && item.status == 'draft' && !complete) OpsNote(l['mct.needAll']),
      if (review && isAuthor) OpsNote(l['mct.ownItem']),
      Wrap(spacing: ZSpace.xs, runSpacing: ZSpace.xs, children: [
        if (write && item.status == 'draft' && complete)
          button('content-submit', 'mct.submit', () => _run(context, () => api.submit(item.id, item.version)), main: true),
        if (review && !isAuthor) button('content-approve', 'mct.approve', () => _decide(context, approve: true), main: true),
        if (review) button('content-reject', 'mct.reject', () => _decide(context, approve: false)),
        if (write && schedulable)
          button('content-schedule', item.status == 'scheduled' ? 'mct.reschedule' : 'mct.schedule', () => _schedule(context), main: item.status == 'approved'),
        if (write && item.status == 'scheduled') button('content-unschedule', 'mct.unschedule', () => _run(context, () => api.unschedule(item.id))),
        if (write) button('content-edit', 'mct.edit', () => _edit(context)),
        if (write) button('content-archive', 'mct.archive', () => _archive(context)),
      ]),
    ]);
  }
}
