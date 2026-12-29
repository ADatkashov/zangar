import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'booking_row.dart';
import 'hours_screen.dart';
import 'money/finance_screen.dart';
import 'money/money_model.dart';
import 'services_screen.dart';
import '../ui/biz_hero.dart';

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
    final z = ZangarColors.of(context);
    return Scaffold(
      body: BeautyLoad<_Home>(
        load: _load,
        builder: (context, data, reload) {
          final salon = data.salon;
          final visits = data.visits.items;
          final now = CityTime.now();
          bool isToday(Appointment v) => DateUtils.isSameDay(v.start, now);
          final active = visits.where((v) => _active.contains(v.status)).length;
          final waiting = visits.where((v) => v.status == 'pending').toList()..sort((a, b) => a.start.compareTo(b.start));
          final upcoming = visits.where((v) => _active.contains(v.status) && v.end.isAfter(now)).toList()
            ..sort((a, b) => a.start.compareTo(b.start));
          void push(Widget screen) =>
              Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen)).then((_) => reload());
          Widget gap() => const SizedBox(height: 10);
          return Column(children: [
            BeautyHeader(
              titleWidget: Text.rich(
                TextSpan(children: [
                  const TextSpan(text: 'ZANGAR ', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                  TextSpan(text: 'Business', style: TextStyle(color: z.primary, fontWeight: FontWeight.w700, fontSize: 17)),
                ]),
                style: const TextStyle(fontSize: 22),
              ),
              subtitle: '${capitalized(day(context, now))} · ${cityName(s, salon.city)}',
              actions: actions,
            ),
            Expanded(
              // Built whole (a bounded page), so every block exists for accessibility and links.
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.md),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  BizHero(gradient: beautyHeroGradient, children: [
                    Row(children: [
                      Expanded(child: Text(s['yourBusiness'], style: TextStyle(color: Colors.white.withValues(alpha: .75)))),
                      const Icon(Icons.content_cut, color: Colors.white, size: 30),
                    ]),
                    Text(salon.name, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
                    Text([cityName(s, salon.city), ?salon.address].join(' · '),
                        style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: .75))),
                    const SizedBox(height: ZSpace.md),
                    Row(children: [
                      Expanded(
                        child: Text.rich(TextSpan(children: [
                          TextSpan(text: '$active ', style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
                          TextSpan(text: s['activeNow'], style: TextStyle(color: Colors.white.withValues(alpha: .75))),
                        ])),
                      ),
                      FilledButton(
                        key: const Key('hero-bookings'),
                        style: FilledButton.styleFrom(
                            backgroundColor: Colors.white, foregroundColor: const Color(0xFF362478), minimumSize: const Size(0, 44)),
                        onPressed: openBookings,
                        child: Text('${s['navRecords']} →'),
                      ),
                    ]),
                  ]),
                  if (salon.suspended) ...[gap(), BeautyNote(s['suspended'], warning: true)],
                  if (data.visits.truncated) ...[gap(), BeautyNote(s['truncated'], warning: true)],
                  SectionTitle(s['today']),
                  gap(),
                  MetricRow([
                    Metric(
                      label: s['revenue'],
                      value: money(MoneyStats(visits, periodRange(Period.today, now)).paid),
                      note: s['confirmedNote'],
                      icon: Icons.receipt_long_outlined,
                      onTap: () => push(FinanceScreen(api: api)),
                    ),
                    Metric(label: s['activeLabel'], value: '$active', note: s['activeNote'], icon: Icons.assignment_outlined),
                  ]),
                  gap(),
                  MetricRow([
                    Metric(label: s['newLabel'], value: '${waiting.length}', note: s['newNote'], icon: Icons.schedule),
                    Metric(
                      label: s['doneLabel'],
                      value: '${visits.where((v) => isToday(v) && v.status == 'completed').length}',
                      note: s['doneNote'],
                      icon: Icons.check,
                    ),
                  ]),
                  if (waiting.isNotEmpty) ...[
                    SectionTitle(s['attention'], link: s['seeAll'], onLink: openBookings),
                    for (final v in waiting.take(3)) ...[gap(), BookingRow(api: api, visit: v, reload: reload)],
                  ],
                  SectionTitle(s['upcoming']),
                  gap(),
                  if (upcoming.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: ZSpace.md),
                      child: Text(s['noBookings'], key: const Key('home-empty'), textAlign: TextAlign.center),
                    ),
                  for (final v in upcoming.take(5)) ...[BookingRow(api: api, visit: v, reload: reload), gap()],
                  SectionTitle(s['quickActions']),
                  gap(),
                  MetricRow([
                    _Quick(const Key('quick-services'), Icons.content_cut, s['services'], () => push(ServicesScreen(api: api))),
                    _Quick(const Key('quick-hours'), Icons.schedule, s['hours'], () => push(HoursScreen(api: api))),
                    _Quick(const Key('quick-finance'), Icons.receipt_long_outlined, s['finance'], () => push(FinanceScreen(api: api))),
                  ]),
                ]),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

class _Quick extends StatelessWidget {
  const _Quick(Key key, this.icon, this.label, this.onTap) : super(key: key);
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => BeautyCard(
        padding: EdgeInsets.zero,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: ZSpace.xs),
            child: Column(children: [
              Icon(icon, color: ZangarColors.of(context).primary),
              const SizedBox(height: ZSpace.xs),
              Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );
}
