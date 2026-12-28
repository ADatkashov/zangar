import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/ref_card.dart';
import 'appointment.dart';
import 'beauty_api.dart';
import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'booking_row.dart';
import 'hours_screen.dart';
import 'salon.dart';
import 'services_screen.dart';

class BeautyHomeTab extends StatelessWidget {
  const BeautyHomeTab({super.key, required this.api, required this.openBookings});
  final BeautyApi api;
  final VoidCallback openBookings;

  Future<(Salon, List<Appointment>)> _load() async {
    final both = await Future.wait<Object>([api.salon(), api.appointments()]);
    return (both[0] as Salon, both[1] as List<Appointment>);
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return Scaffold(
      body: BeautyLoad<(Salon, List<Appointment>)>(
        load: _load,
        builder: (context, data, reload) {
          final (salon, visits) = data;
          final now = CityTime.now();
          final today = visits.where((v) =>
              DateUtils.isSameDay(v.start, now) && v.status != 'cancelled' && v.status != 'declined');
          final upcoming = visits.where((v) => !Appointment.closed.contains(v.status) && v.end.isAfter(now)).toList()
            ..sort((a, b) => a.start.compareTo(b.start));
          void open(Widget screen) =>
              Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen)).then((_) => reload());
          return Column(children: [
            BeautyPageHeader(title: salon.name, subtitle: '${cityName(s, salon.city)} · ${day(context, now)}'),
            Expanded(
              child: BeautyList(children: [
                if (salon.suspended) BeautyNote(s['suspended'], warning: true, icon: Icons.block),
                IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(child: _Metric('${today.length}', s['todayCount'])),
                    const SizedBox(width: 10),
                    Expanded(child: _Metric('${visits.where((v) => v.status == 'pending').length}', s['waitingCount'])),
                  ]),
                ),
                Row(children: [
                  Expanded(child: _Quick(const Key('quick-services'), Icons.content_cut, s['services'], () => open(ServicesScreen(api: api)))),
                  const SizedBox(width: 10),
                  Expanded(child: _Quick(const Key('quick-hours'), Icons.schedule, s['hours'], () => open(HoursScreen(api: api)))),
                ]),
                Row(children: [
                  Expanded(child: Text(s['upcoming'], style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
                  TextButton(onPressed: openBookings, child: Text('${s['allBookings']} →')),
                ]),
                if (upcoming.isEmpty) RefCard(child: Text(s['noUpcoming'], key: const Key('home-empty'))),
                for (final visit in upcoming.take(5)) BookingRow(api: api, visit: visit, reload: reload),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.value, this.label);
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return RefCard(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        Text(label, style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
      ]),
    );
  }
}

class _Quick extends StatelessWidget {
  const _Quick(this.id, this.icon, this.label, this.onTap);
  final Key id;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => RefCard(
        padding: EdgeInsets.zero,
        child: InkWell(
          key: id,
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Column(children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 4),
              Text(label, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ]),
          ),
        ),
      );
}
