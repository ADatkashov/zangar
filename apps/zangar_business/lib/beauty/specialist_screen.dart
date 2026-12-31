import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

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

  Future<void> _push(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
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
          final z = ZV31.of(context);
          Widget row(String key, IconData icon, String title, VoidCallback onTap, [String? subtitle]) => ZV31ListRow(
              key: Key(key), leading: SalonIconTile(icon), title: title, subtitle: subtitle, onTap: onTap);
          return BeautyList(children: [
            ZV31ListRow(
              leading: SalonPerson(m.name, photoUrl: m.photoUrl),
              title: m.name,
              subtitle: [
                if (!m.active || m.invited) s[specialistStatus(m).$1],
                s[m.linked ? 'linked' : 'notLinked'],
                ?ratings.label(m.id),
              ].join(' · '),
              showChevron: false,
            ),
            if (!truncated)
              Text('${s['weekBookings']}: ${week.bookings} · ${s['noShows']}: ${week.noShows}',
                  style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            if (m.active)
              SalonSwitchRow(
                switchKey: const Key('available'),
                title: s['acceptsBookings'],
                value: m.available,
                onChanged: (v) => _run(() => widget.api.setAvailable(m.id, v)),
              ),
            SalonDivided([
              row('master-schedule', Icons.schedule, s['masterSchedule'],
                  () => _push(SpecialistScheduleScreen(api: widget.api, specialist: m)), s['masterScheduleSub']),
              row('time-off', Icons.calendar_today_outlined, s['timeOff'],
                  () => _push(TimeOffScreen(api: widget.api, specialist: m)), s['timeOffSub']),
              row('master-reviews', Icons.star_outline, s['reviews'],
                  () => _push(ReviewsScreen(api: widget.api, specialist: m))),
              row(
                  'master-photo',
                  Icons.photo_camera_outlined,
                  s['masterPhoto'],
                  () => _run(() => widget.media.addImage(context, widget.api, ImageTarget.specialist(m.id))),
                  s[m.photoUrl == null ? 'notUploaded' : 'uploaded']),
              row('rename', Icons.edit_outlined, s['rename'], () => _rename(m)),
            ]),
            if (m.active) InviteCard(api: widget.api, specialist: m, changed: () => setState(() => _revision++)),
            TextButton(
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
