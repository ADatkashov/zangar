import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../admin/access.dart' show Perm;
import '../../../admin/access_scope.dart';
import '../../../marketing/ops/budget_api.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'ops_dialogs.dart';
import 'ops_load.dart';

/// Marketing emergency stop, on top of every Marketing tab. Engaging pauses active paid campaigns and blocks launches
/// and marketing push; releasing resumes nothing by itself.
class EmergencyStopBar extends StatelessWidget {
  const EmergencyStopBar({super.key, required this.api, required this.onChanged, this.onlyWhenEngaged = false, this.offNote});
  final BudgetApi api;

  /// Called after the switch changed, so the tabs below reload.
  final VoidCallback onChanged;

  /// Left out while the stop is off: for the pages whose frames do not draw it.
  final bool onlyWhenEngaged;

  /// Line shown instead while the stop is off (phone overview, 9615:422269).
  final String? offNote;

  Future<void> _switch(BuildContext context, bool engage, VoidCallback reload) async {
    final l = Loc.of(context);
    final reason = await opsConfirm(
      context,
      title: l[engage ? 'mo.stop.engageTitle' : 'mo.stop.releaseTitle'],
      message: l[engage ? 'mo.stop.engageBody' : 'mo.stop.releaseBody'],
      confirmLabel: l[engage ? 'mo.stop.engage' : 'mo.stop.release'],
      askReason: true,
      danger: engage,
    );
    if (reason == null || !context.mounted) return;
    StopState? state;
    final ok = await runOps(context, () async => state = engage ? await api.engageStop(reason) : await api.releaseStop(reason));
    if (!ok || !context.mounted) return;
    if (engage) {
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('${l['mo.stop.paused']}: ${state!.paused}')));
    }
    reload();
    onChanged();
  }

  @override
  Widget build(BuildContext context) => OpsLoad<StopState>(
    prefix: 'stop',
    compact: true,
    load: api.stopState,
    builder: (context, s, reload) {
      if (onlyWhenEngaged && !s.engaged) {
        final note = offNote;
        if (note == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
          child: Text(note, key: const Key('stop-off-note'), style: Theme.of(context).textTheme.bodySmall),
        );
      }
      final l = Loc.of(context);
      final scheme = Theme.of(context).colorScheme;
      final t = Theme.of(context).textTheme;
      final canEngage = !s.engaged && AccessScope.can(context, Perm.marketingBudget);
      final canRelease = s.engaged && AccessScope.can(context, Perm.marketingSpendConfirm);
      final color = s.engaged ? scheme.onErrorContainer : scheme.onSurface;
      return Padding(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.xs),
        child: Semantics(
          container: true,
          liveRegion: s.engaged,
          child: DecoratedBox(
            key: const Key('stop-bar'),
            decoration: BoxDecoration(
              color: s.engaged ? scheme.errorContainer : null,
              border: Border.all(color: s.engaged ? scheme.error : Theme.of(context).dividerColor),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(ZSpace.md),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: ZSpace.sm,
                  runSpacing: ZSpace.xs,
                  children: [
                    Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l[s.engaged ? 'mo.stop.on' : 'mo.stop.off'], style: t.titleSmall?.copyWith(color: color)),
                      if (s.engaged)
                        Text([?s.reason, if (s.changedAt != null) dateTime(s.changedAt!)].join(' · '), style: t.bodySmall?.copyWith(color: color)),
                    ]),
                    if (canEngage)
                      FilledButton.icon(
                        key: const Key('stop-engage'),
                        style: inlineButton.copyWith(backgroundColor: WidgetStatePropertyAll(scheme.error), foregroundColor: WidgetStatePropertyAll(scheme.onError)),
                        onPressed: () => _switch(context, true, reload),
                        icon: const Icon(Icons.front_hand),
                        label: Text(l['mo.stop.engage']),
                      ),
                    if (canRelease)
                      OutlinedButton(key: const Key('stop-release'), style: inlineButton, onPressed: () => _switch(context, false, reload), child: Text(l['mo.stop.release'])),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
