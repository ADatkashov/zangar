import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart' show CityTime;

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'invite_card.dart';
import 'media/beauty_media.dart';
import 'money/money_model.dart';
import 'reviews_screen.dart';
import 'specialist_schedule_screen.dart';
import 'text_prompt.dart';
import 'time_off_screen.dart';

(String, String) specialistStatus(Specialist m) => !m.active
    ? ('deactivated', 'none')
    : m.invited
        ? ('invited', 'pending')
        : m.available
            ? ('available', 'succeeded')
            : ('unavailable', 'none');

/// One specialist: availability, account invite, time off, name and activation.
class SpecialistScreen extends StatefulWidget {
  const SpecialistScreen({super.key, required this.api, required this.id, this.media = const BeautyMedia()});
  final BeautyApi api;
  final BeautyMedia media;
  final String id;

  @override
  State<SpecialistScreen> createState() => _SpecialistScreenState();
}

class _SpecialistScreenState extends State<SpecialistScreen> {
  int _revision = 0;

  /// There is no read of one specialist: the list is the source. This week's counts come from the bookings.
  Future<(Specialist, MoneyStats, bool, ReviewSummaries)> _load() async {
    final m = (await widget.api.specialists())
        .firstWhere((m) => m.id == widget.id, orElse: () => throw const BeautyException('specialist_not_found'));
    final week = periodRange(Period.week, CityTime.now());
    final visits = await widget.api.appointmentList(from: week.start, to: week.end);
    return (
      m,
      MoneyStats(visits.items.where((v) => v.specialistId == m.id), week),
      visits.truncated,
      await ReviewSummaries.load(widget.api),
    );
  }

  Future<void> _run(Future<Object?> Function() action) async {
    await beautyRun(context, action);
    if (mounted) setState(() => _revision++);
  }

  Future<void> _rename(Specialist m) async {
    final s = BeautyStrings.of(context);
    final name = await promptText(context, title: s['rename'], label: s['masterName'], action: s['save'], initial: m.name);
    if (name != null) await _run(() => widget.api.updateSpecialist(m.id, name: name, active: m.active));
  }

  Future<void> _toggleActive(Specialist m) async {
    final s = BeautyStrings.of(context);
    if (m.active && !await beautyConfirm(context, title: s['deactivateAsk'], body: m.name, action: s['deactivate'])) return;
    await _run(() => widget.api.updateSpecialist(m.id, name: m.name, active: !m.active));
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return BeautyPage(
      title: s['master'],
      body: BeautyLoad<(Specialist, MoneyStats, bool, ReviewSummaries)>(
        key: ValueKey(_revision),
        load: _load,
        builder: (context, data, _) {
          final (m, week, truncated, ratings) = data;
          final (status, colors) = specialistStatus(m);
          return BeautyList(children: [
            BeautyRows(children: [
              BeautyRow(
                initial: m.name.characters.first,
                imageUrl: m.photoUrl,
                title: m.name,
                subtitle: [s[m.linked ? 'linked' : 'notLinked'], ?ratings.label(m.id)].join(' · '),
                trailing: BeautyChip(s[status], statusColors(context, colors)),
              ),
            ]),
            if (!truncated)
              MetricRow([Metric(value: '${week.bookings}', label: s['weekBookings']), Metric(value: '${week.noShows}', label: s['noShows'])]),
            BeautyRows(children: [
              BeautyRow(
                key: const Key('master-schedule'),
                icon: Icons.schedule,
                title: s['masterSchedule'],
                subtitle: s['masterScheduleSub'],
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => SpecialistScheduleScreen(api: widget.api, specialist: m))),
              ),
              BeautyRow(
                key: const Key('time-off'),
                icon: Icons.wb_sunny_outlined,
                title: s['timeOff'],
                subtitle: s['timeOffSub'],
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => TimeOffScreen(api: widget.api, specialist: m))),
              ),
              BeautyRow(
                key: const Key('master-reviews'),
                icon: Icons.star_outline,
                title: s['reviews'],
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => ReviewsScreen(api: widget.api, specialist: m))),
              ),
              BeautyRow(
                key: const Key('master-photo'),
                icon: Icons.photo_camera_outlined,
                title: s['masterPhoto'],
                subtitle: s[m.photoUrl == null ? 'notUploaded' : 'uploaded'],
                onTap: () => _run(() => widget.media.addImage(context, widget.api, ImageTarget.specialist(m.id))),
              ),
              BeautyRow(key: const Key('rename'), icon: Icons.edit_outlined, title: s['rename'], onTap: () => _rename(m)),
            ]),
            if (m.active)
              BeautyCard(
                padding: EdgeInsets.zero,
                child: SwitchListTile(
                  key: const Key('available'),
                  title: Text(s['acceptsBookings']),
                  value: m.available,
                  onChanged: (v) => _run(() => widget.api.setAvailable(m.id, v)),
                ),
              ),
            if (m.active) InviteCard(api: widget.api, specialist: m, changed: () => setState(() => _revision++)),
            OutlinedButton(
              key: const Key('toggle-active'),
              onPressed: () => _toggleActive(m),
              child: Text(s[m.active ? 'deactivate' : 'activate']),
            ),
          ]);
        },
      ),
    );
  }
}
