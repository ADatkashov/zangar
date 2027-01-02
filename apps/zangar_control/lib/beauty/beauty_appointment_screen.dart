import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/amount_format.dart';
import '../ui/people_v31.dart';
import '../ui/strings.dart';
import 'beauty_kit.dart';
import 'beauty_labels.dart';

/// Read-only appointment card with its status history (V3.1 127:248158). Control has no appointment actions in Beauty;
/// only the statuses the visit has actually passed are listed.
class BeautyAppointmentScreen extends StatelessWidget {
  const BeautyAppointmentScreen({super.key, required this.api, required this.id});
  final BeautyControlApi api;
  final String id;

  @override
  Widget build(BuildContext context) => PeopleTheme(
        builder: (context) => BeautyLoad<ControlAppointmentDetail>(
          load: () => api.appointment(id),
          builder: (context, data, _) {
            final details = _details(context, data.appointment);
            final history = _history(context, data.history);
            return Scaffold(
              appBar: AppBar(
                title: Text('${Strings.of(context)['beautyAppointment']} ${data.appointment.visit.number}'),
              ),
              body: LayoutBuilder(
                builder: (context, bounds) => ListView(
                  padding: const EdgeInsets.all(24),
                  children: bounds.maxWidth < 760
                      ? [details, const SizedBox(height: 16), history]
                      : [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 5, child: details),
                              const SizedBox(width: 16),
                              Expanded(flex: 3, child: history),
                            ],
                          ),
                        ],
                ),
              ),
            );
          },
        ),
      );

  Widget _details(BuildContext context, ControlAppointment a) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final v = a.visit;
    return PCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 16,
            runSpacing: 8,
            children: [
              Text(s['beautyDetails'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
              appointmentTag(s, v.status),
            ],
          ),
          PLine(s['beautySalon'], a.salonName),
          PLine(s['beautyMaster'], v.specialistName ?? s['beautyAnyMaster']),
          PLine(s['beautyVisit'], '${visitTime(v.start)} – ${_clock(v.end)}'),
          if (v.items.isEmpty)
            PLine(s['beautyServices'], v.title)
          else
            for (final item in v.items)
              PLine(
                '${item.title} · ${item.minutes} ${s['beautyMinutes']}',
                '${item.priceFrom ? '${s['priceFromPrefix']} ' : ''}${formatTenge(item.price)}',
              ),
          PLine(s['beautyAmount'], priceOf(s, v)),
          PLine(s['beautyPayment'], paymentLabel(s, v)),
          if (v.cancelReason != null) PLine(s['beautyReason'], v.cancelReason!),
          Text(s['beautyNoClientData'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        ],
      ),
    );
  }

  Widget _history(BuildContext context, List<ControlHistoryEntry> entries) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return PCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['historyTitle'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
          for (final (i, h) in entries.indexed)
            Padding(
              key: Key('beauty-history-$i'),
              padding: const EdgeInsets.only(top: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    i == entries.length - 1 ? Icons.radio_button_checked : Icons.check_circle_outline,
                    size: 22,
                    color: z.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${beautyStatusLabel(s, h.toStatus)} · ${s['beautyActor_${h.actorRole}']}',
                          style: ZV31Text.bodyStrong.copyWith(color: z.ink),
                        ),
                        Text(
                          [visitTime(h.at), ?h.detail].join(' · '),
                          style: ZV31Text.caption.copyWith(color: z.inkMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static String _clock(DateTime t) => '${'${t.hour}'.padLeft(2, '0')}:${'${t.minute}'.padLeft(2, '0')}';
}
