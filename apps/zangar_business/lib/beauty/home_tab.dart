import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'booking_row.dart';
import 'calendar/calendar_model.dart';
import 'salon_screen.dart';
import 'today_cards.dart';
import 'hours_screen.dart';
import 'money/finance_screen.dart';
import 'money/money_model.dart';
import 'services_screen.dart';

const _active = {'confirmed', 'assigned', 'accepted', 'in_progress'};

class _Home {
  const _Home(this.salon, this.visits);
  final Salon salon;
  final AppointmentList visits;
}

/// Today: the salon, its real counts, what needs a decision and what comes next.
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
    return _Home(both[0] as Salon, both[1] as AppointmentList);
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
          final waiting = visits.where((v) => v.status == 'pending').toList()..sort((a, b) => a.start.compareTo(b.start));
          final upcoming = visits.where((v) => _active.contains(v.status) && v.end.isAfter(now)).toList()
            ..sort((a, b) => a.start.compareTo(b.start));
          final later = upcoming.where(isToday).toList();
          final next = later.isEmpty ? upcoming.take(5).toList() : later;
          final booked = visits.where((v) => isToday(v) && occupies(v)).toList();
          void push(Widget screen) =>
              Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen)).then((_) => reload());
          return Column(children: [
            BeautyHeader(
              titleWidget: Text.rich(TextSpan(children: [
                TextSpan(text: 'ZANGAR ', style: ZV31Text.title.copyWith(color: z.ink)),
                TextSpan(text: 'BUSINESS', style: ZV31Text.microStrong.copyWith(color: z.primary)),
              ])),
              subtitle: '${capitalized(MaterialLocalizations.of(context).formatShortMonthDay(now))} · ${cityName(s, salon.city)}',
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
                  for (final v in waiting.take(3)) WaitingCard(key: ValueKey('waiting-${v.id}'), api: api, visit: v, reload: reload),
                  DayFigures(
                    onPaid: () => push(FinanceScreen(api: api)),
                    figures: [
                      ('${booked.length}', s['records'], false),
                      ('${waiting.length}', s['waitingShort'], waiting.isNotEmpty),
                      ('${_unassigned(upcoming, waiting)}', s['unassigned'], _unassigned(upcoming, waiting) > 0),
                      (money(MoneyStats(visits, periodRange(Period.today, now)).paid), s['paidShort'], false),
                    ],
                  ),
                  SalonSection(later.isEmpty ? s['upcoming'] : s['laterToday'],
                      link: s['allBookings'], linkKey: const Key('hero-bookings'), onLink: openBookings),
                  if (next.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(s['noBookings'], key: const Key('home-empty'), textAlign: TextAlign.center),
                    )
                  else
                    SalonDivided([
                      for (final v in next) BookingRow(api: api, visit: v, reload: reload, showDate: !isToday(v)),
                    ]),
                  SalonSection(s['quickActions']),
                  SalonDivided([
                    ZV31ListRow(
                        key: const Key('quick-salon'),
                        icon: ZV31Glyph.mapPin,
                        title: salon.name,
                        subtitle: [cityName(s, salon.city), ?salon.address].join(' · '),
                        onTap: () => push(SalonScreen(api: api))),
                    ZV31ListRow(
                        key: const Key('quick-services'),
                        icon: ZV31Glyph.list,
                        title: s['services'],
                        onTap: () => push(ServicesScreen(api: api))),
                    ZV31ListRow(
                        key: const Key('quick-hours'),
                        icon: ZV31Glyph.clock,
                        title: s['hours'],
                        onTap: () => push(HoursScreen(api: api))),
                    ZV31ListRow(
                        key: const Key('quick-finance'),
                        icon: ZV31Glyph.info,
                        title: s['finance'],
                        onTap: () => push(FinanceScreen(api: api))),
                  ]),
                ]),
              ),
            ),
          ]);
        },
      ),
    );
  }

  /// Standing bookings nobody is assigned to yet.
  int _unassigned(List<Appointment> upcoming, List<Appointment> waiting) =>
      [...upcoming, ...waiting].where((v) => v.specialistId == null).length;
}
