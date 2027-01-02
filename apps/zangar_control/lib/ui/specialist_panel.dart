import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../partners/partners_api.dart';
import 'company_parts.dart';
import 'localization/people_loc.dart';
import 'paged_view.dart';
import 'people_v31.dart';
import 'restrictions/restrict_dialog.dart';
import 'strings.dart';

/// Right column of the specialists frame (127:246568) for the selected specialist.
class SpecialistSidePanel extends StatefulWidget {
  const SpecialistSidePanel({super.key, required this.api, required this.specialist, required this.onChanged, required this.onOpen, this.onHistory});
  final VoidCallback? onHistory;
  final PartnersApi api;
  final GlobalSpecialist specialist;
  final ValueChanged<GlobalSpecialist> onChanged;
  final VoidCallback onOpen;

  @override
  State<SpecialistSidePanel> createState() => _SpecialistSidePanelState();
}

class _SpecialistSidePanelState extends State<SpecialistSidePanel> {
  late Future<List<ScheduleDay>> _schedule = widget.api.specialistSchedule(widget.specialist.id);
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, GlobalSpecialist next) async {
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) widget.onChanged(next);
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(s['dirActionFailed'])));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify(bool v) => _run(() => widget.api.setSpecialistVerified(widget.specialist.id, v), widget.specialist.copyWith(verified: v));

  Future<void> _restrict(bool v) async {
    final s = Strings.of(context);
    final terms = await askSpecialistRestriction(context, restrict: v, title: s['specialistRestrict'], body: s['specialistRestrictBody']);
    if (terms == null || !mounted) return;
    await _run(() => widget.api.setSpecialistRestricted(widget.specialist.id, v, terms), widget.specialist.copyWith(restricted: v));
  }

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final s = Strings.of(context);
    final p = PeopleStrings.of(context);
    final g = widget.specialist;
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final specialty = g.specialty(s.lang) ?? '';
    final writable = !_busy && AccessScope.can(context, Perm.catalogWrite);
    const days = ['wdMon', 'wdTue', 'wdWed', 'wdThu', 'wdFri', 'wdSat', 'wdSun'];
    Widget toggle(Key key, String title, bool value, ValueChanged<bool> onChanged) => SwitchListTile(
      key: key,
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: ZV31Text.body.copyWith(color: z.ink)),
      value: value,
      onChanged: writable ? onChanged : null,
    );
    return PSidePanel(
      key: const Key('specialist-panel'),
      footer: widget.onHistory == null
          ? null
          : OutlinedButton.icon(
              key: const Key('specialist-history'),
              style: outlineButton(context),
              onPressed: widget.onHistory,
              icon: const Icon(Icons.history, size: 20),
              label: Text(s['spOrdersHistory']),
            ),
      children: [
        // The frame draws no button: the header leads to the profile.
        Tooltip(
          message: p['openProfile'],
          child: InkWell(
            key: const Key('specialist-open'),
            onTap: widget.onOpen,
            child: Row(
              children: [
                PAvatar(name: g.name),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(g.name, style: ZV31Text.title.copyWith(color: z.ink)),
                      Text([g.partnerName, if (specialty.isNotEmpty) specialty].join(' · '), style: muted),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        if ((g.phone ?? '').isNotEmpty) PLine(p['phone'], g.phone!),
        if (g.rating != null) PLine(p['ratingLabel'], '${ratingText(s.lang, g.rating!)} · ${p['reviews']}: ${g.reviews}'),
        PLine(p['availability'], g.available ? p['available'] : p['unavailable']),
        const SizedBox(height: 8),
        Text(s['spSchedule'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
        const SizedBox(height: 4),
        FutureBuilder<List<ScheduleDay>>(
          future: _schedule,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) return const ZSkeleton(height: 40);
            if (snapshot.hasError) {
              return LoadFailure(
                error: snapshot.error!,
                onRetry: () => setState(() {
                  _schedule = widget.api.specialistSchedule(g.id);
                }),
              );
            }
            final list = snapshot.data ?? const <ScheduleDay>[];
            if (list.isEmpty) return Text('—', style: muted);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final d in list) PLine(s[days[(d.weekday - 1).clamp(0, 6)]], '${d.start}–${d.end}')],
            );
          },
        ),
        const SizedBox(height: 8),
        Text(p['checkSection'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
        toggle(const Key('panel-verified'), s['spVerify'], g.verified, _verify),
        toggle(const Key('panel-restricted'), s['spRestrict'], g.restricted, _restrict),
        Text(s['specialistRestrictBody'], style: muted),
      ],
    );
  }
}
