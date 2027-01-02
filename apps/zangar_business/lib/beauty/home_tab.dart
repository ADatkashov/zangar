import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/biz_wordmark.dart';
import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'booking_row.dart';
import 'calendar/calendar_model.dart';
import 'calendar/free_windows.dart';
import 'money/finance_screen.dart';
import 'money/money_model.dart';
import 'today_cards.dart';

const _active = {'confirmed', 'assigned', 'accepted', 'in_progress'};

class _Home {
  const _Home(this.salon, this.visits, this.freeMaster);
  final Salon salon;
  final AppointmentList visits;
  final String? freeMaster;
}

List<Appointment> _waiting(Iterable<Appointment> visits) =>
    visits.where((v) => v.status == 'pending').toList()..sort((a, b) => a.start.compareTo(b.start));

/// Today, as BZ-V3-140: the next request to decide, the day's real counts and what comes later today.
class BeautyHomeTab extends StatelessWidget {
  const BeautyHomeTab({super.key, required this.api, required this.openBookings, this.actions = const []});
  final BeautyApi api;
  final VoidCallback openBookings;
  final List<Widget> actions;

  Future<_Home> _load() async {
    final today = DateUtils.dateOnly(CityTime.now());
    // Future.wait, not a record's `.wait`: the first refusal must arrive as a BeautyException.
    final both = await Future.wait<Object>([
      api.salon(),
      api.appointmentList(from: DateUtils.addDaysToDate(today, -7), to: DateUtils.addDaysToDate(today, 90)),
    ]);
    final visits = both[1] as AppointmentList;
    return _Home(both[0] as Salon, visits, await _freeMaster(visits));
  }

  /// The first name of the first request's specialist, only when every source says they are free then.
  Future<String?> _freeMaster(AppointmentList visits) async {
    final request = _waiting(visits.items).firstOrNull;
    final id = request?.specialistId;
    if (request == null || id == null || visits.truncated || !request.start.isAfter(CityTime.now())) return null;
    try {
      final results = await Future.wait<Object>(
          [api.specialists(), api.schedule(), api.specialistSchedule(id), api.timeOffs(id)]);
      final masters = results[0] as List<Specialist>;
      final master = masters.where((m) => m.id == id && m.active && m.available && !m.restricted).firstOrNull;
      if (master == null) return null;
      final free = isFreeFor(
          visit: request,
          salonHours: results[1] as List<WorkingDay>,
          own: results[2] as SpecialistSchedule,
          visits: visits.items,
          away: results[3] as List<TimeOff>);
      return free ? shortName(master.name, [for (final m in masters) if (m.active) m.name]) : null;
    } on Object {
      // The card then says nothing about the time.
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZV31.of(context);
    return Scaffold(
      body: BeautyLoad<_Home>(
        load: _load,
        builder: (context, data, reload) {
          final salon = data.salon;
          final visits = data.visits.items;
          final now = CityTime.now();
          bool isToday(Appointment v) => DateUtils.isSameDay(v.start, now);
          final waiting = _waiting(visits);
          final upcoming = visits.where((v) => _active.contains(v.status) && v.end.isAfter(now)).toList()
            ..sort((a, b) => a.start.compareTo(b.start));
          final later = upcoming.where(isToday).toList();
          final booked = visits.where((v) => isToday(v) && occupies(v)).toList();
          final unassigned = [...upcoming, ...waiting].where((v) => v.specialistId == null).length;
          return Column(children: [
            BeautyHeader(
              titleWidget: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: BizWordmark(markHeight: 22, color: z.ink, mark: z.primary, badge: z.primary, badgeText: z.onPrimary),
                ),
              ),
              subtitle: '${zDayMonth(now, Localizations.localeOf(context).languageCode)} · ${cityName(s, salon.city)}',
              actions: actions,
            ),
            Expanded(
              // Built whole (a bounded page), so every block exists for accessibility and links.
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                  if (salon.suspended) BizNote(s['suspended'], warning: true),
                  if (data.visits.truncated) BizNote(s['truncated'], warning: true),
                  if (waiting.firstOrNull case final v?)
                    WaitingCard(
                        key: ValueKey('waiting-${v.id}'), api: api, visit: v, reload: reload, freeMaster: data.freeMaster),
                  DayFigures(
                    onPaid: () => Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: (_) => FinanceScreen(api: api)))
                        .then((_) => reload()),
                    figures: [
                      ('${booked.length}', s['records'], false),
                      ('${waiting.length}', s['waitingShort'], waiting.isNotEmpty),
                      ('$unassigned', s['unassigned'], unassigned > 0),
                      (money(MoneyStats(visits, periodRange(Period.today, now)).paid), s['paidShort'], false),
                    ],
                  ),
                  SalonSection(s['laterToday'], link: s['allBookings'], linkKey: const Key('hero-bookings'), onLink: openBookings),
                  if (later.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(s['noMoreToday'], key: const Key('home-empty'), textAlign: TextAlign.center),
                    )
                  else
                    SalonDivided([for (final v in later) BookingRow(api: api, visit: v, reload: reload)]),
                ]),
              ),
            ),
          ]);
        },
      ),
    );
  }
}
