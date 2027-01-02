import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/shell_page.dart';
import '../ui/people_v31.dart';
import '../ui/strings.dart';
import 'beauty_kit.dart';
import 'beauty_labels.dart';

/// The statuses still ahead of a visit that is going on; a visit that has ended has none.
const _ahead = {
  'pending': ['confirmed', 'completed'],
  'confirmed': ['completed'],
  'assigned': ['completed'],
  'accepted': ['completed'],
  'in_progress': ['completed'],
};

/// Read-only appointment card with its status history (V3.1 127:248158). Control has no appointment actions in Beauty.
class BeautyAppointmentScreen extends StatelessWidget {
  const BeautyAppointmentScreen({super.key, required this.api, required this.id});
  final BeautyControlApi api;
  final String id;

  @override
  Widget build(BuildContext context) => PeopleTheme(
        builder: (context) => BeautyLoad<ControlAppointmentDetail>(
          load: () => api.appointment(id),
          builder: (context, data, _) {
            final title = '${Strings.of(context)['beautyAppointment']} ${data.appointment.visit.number}';
            final details = _details(context, data.appointment);
            final history = _history(context, data.appointment.visit.status, data.history);
            return ShellPage(
              title: title,
              builder: (context, inShell) => Scaffold(
                appBar: inShell ? null : AppBar(title: Text(title)),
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
          PLine(s['beautyVisit'], formatWhen(s.lang, v.start)),
          PLine(s['beautyServices'], v.fullTitle),
          PLine(s['beautyAmount'], priceOf(s, v)),
          PLine(s['beautyPayment'], paymentLabel(s, v)),
          Text(s['beautyNoClientData'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        ],
      ),
    );
  }

  Widget _history(BuildContext context, String status, List<ControlHistoryEntry> entries) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return PCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['historyTitle'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
          for (final (i, h) in entries.indexed)
            _step(
              context,
              key: Key('beauty-history-$i'),
              icon: i == entries.length - 1 ? Icons.radio_button_checked : Icons.check_circle_outline,
              title: '${beautyStatusLabel(s, h.toStatus)} · ${s['beautyActor_${h.actorRole}']}',
              when: formatWhen(s.lang, h.at),
              detail: h.detail,
            ),
          for (final next in _ahead[status] ?? const <String>[])
            _step(context, key: Key('beauty-history-next-$next'), icon: Icons.radio_button_unchecked, title: beautyStatusLabel(s, next)),
        ],
      ),
    );
  }

  /// A passed status has its time; one still ahead is muted and has none.
  Widget _step(BuildContext context, {required Key key, required IconData icon, required String title, String? when, String? detail}) {
    final z = ZV31.of(context);
    final passed = when != null;
    return Padding(
      key: key,
      padding: const EdgeInsets.only(top: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: passed ? z.primary : z.inkMuted),
          const SizedBox(width: 12),
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              children: [
                Text(title, style: passed ? ZV31Text.bodyStrong.copyWith(color: z.ink) : ZV31Text.body.copyWith(color: z.inkMuted)),
                if (when != null) Text(when, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                if (detail != null) SizedBox(width: double.infinity, child: Text(detail, style: ZV31Text.caption.copyWith(color: z.inkMuted))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
