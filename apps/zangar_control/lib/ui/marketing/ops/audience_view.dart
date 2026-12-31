import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../admin/access.dart' show Perm;
import '../../../admin/access_scope.dart';
import '../../../marketing/ops/audience_api.dart';
import '../../../marketing/ops/options_api.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../form_page.dart';
import '../../localization/loc.dart';
import 'ops_dialogs.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';
import 'segment_form.dart';

const _audiences = ['CLIENT', 'PRO', 'BUSINESS'];

/// Choose an audience and see how many people it has, how many agreed to marketing and how many can be reached, for the
/// whole audience and for each of its segments. Counts only.
class AudienceView extends StatefulWidget {
  const AudienceView({super.key, required this.api, required this.options});
  final AudienceApi api;
  final OptionsApi options;

  @override
  State<AudienceView> createState() => _AudienceViewState();
}

class _AudienceViewState extends State<AudienceView> {
  String _audience = 'CLIENT';
  int _revision = 0;

  Future<void> _create() async {
    final saved = await pushFormPage(
      context,
      SegmentForm(
        api: widget.api,
        options: widget.options,
        audience: _audience,
      ),
    );
    if (saved == true && mounted) setState(() => _revision++);
  }

  Future<void> _deactivate(AudienceSegment s) async {
    final l = Loc.of(context);
    final ok = await opsConfirm(
      context,
      title: l['mk.seg.deactivate'],
      message: '${s.name}: ${l['mk.seg.deactivateBody']}',
      confirmLabel: l['mk.seg.deactivate'],
      danger: true,
    );
    if (ok == null || !mounted) return;
    if (await runOps(context, () => widget.api.deactivate(s.id))) setState(() => _revision++);
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return ListView(
      key: const Key('audience-scroll'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        OpsChips(prefix: 'audience', values: {for (final a in _audiences) a: l['mau.$a']}, selected: _audience, onSelected: (v) => setState(() => _audience = v)),
        OpsLoad<List<AudienceCount>>(
          key: ValueKey('count-$_audience'),
          prefix: 'audience-count',
          compact: true,
          load: widget.api.audiences,
          builder: (context, all, _) => _counts(l, all.where((a) => a.audience == _audience).firstOrNull),
        ),
        OpsNote(l['mau.note']),
        OpsTitle(l['mau.segments']),
        if (AccessScope.can(context, Perm.marketingWrite))
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              key: const Key('segment-create'),
              style: inlineButton,
              onPressed: _create,
              icon: const Icon(Icons.add),
              label: Text(l['mk.seg.create']),
            ),
          ),
        OpsLoad<List<AudienceSegment>>(
          key: ValueKey('segments-$_audience-$_revision'),
          prefix: 'audience-segments',
          compact: true,
          load: widget.api.segments,
          builder: (context, all, _) {
            final mine = all.where((s) => s.audience == _audience).toList();
            if (mine.isEmpty) return Text(l['mau.noSegments'], key: const Key('audience-no-segments'));
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final s in mine) _segment(l, s)]);
          },
        ),
      ],
    );
  }

  Widget _counts(Loc l, AudienceCount? a) {
    if (a == null) return Text(l['mau.noData'], key: const Key('audience-no-data'));
    Widget line(String key, String label, int? n) => ListTile(
      key: Key('audience-$key'),
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      trailing: Text(n == null ? l['mau.hidden'].replaceAll('{n}', '${a.minCohort}') : '$n'),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      line('people', l['mau.people'], a.people),
      line('consented', l['mau.consented'], a.consented),
      line('device', l['mau.withDevice'], a.withDevice),
    ]);
  }

  Widget _segment(Loc l, AudienceSegment s) => OpsLoad<SegmentSize>(
    key: ValueKey('segment-${s.id}'),
    prefix: 'audience-segment-${s.id}',
    compact: true,
    load: () => widget.api.estimate(s.id),
    builder: (context, e, _) {
      String n(int? v) => v == null ? l['mau.hidden'].replaceAll('{n}', '${e.minCohort}') : '$v';
      return ListTile(
        key: Key('audience-seg-${s.id}'),
        contentPadding: EdgeInsets.zero,
        title: Text(s.name),
        subtitle: Text(
          '${l['mau.people']}: ${n(e.size)} · ${l['mau.consented']}: ${n(e.reachable)}',
        ),
        trailing: AccessScope.can(context, Perm.marketingWrite)
            ? IconButton(
                key: Key('audience-off-${s.id}'),
                tooltip: l['mk.seg.deactivate'],
                onPressed: () => _deactivate(s),
                icon: const Icon(Icons.block),
              )
            : null,
      );
    },
  );
}
