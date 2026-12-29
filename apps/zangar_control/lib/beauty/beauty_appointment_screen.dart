import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/amount_format.dart';
import '../ui/section_layout.dart';
import '../ui/strings.dart';
import 'beauty_appointments_screen.dart';
import 'beauty_kit.dart';

/// Read-only appointment card with its status history. Control has no appointment actions in Beauty.
class BeautyAppointmentScreen extends StatelessWidget {
  const BeautyAppointmentScreen({super.key, required this.api, required this.id});
  final BeautyControlApi api;
  final String id;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s['beautyAppointment'])),
      body: BeautyLoad<ControlAppointmentDetail>(
        load: () => api.appointment(id),
        builder: (context, data, _) {
          final a = data.appointment;
          final v = a.visit;
          final details = _Card(title: s['beautyDetails'], children: [
            _Line(s['beautySalon'], a.salonName),
            _Line(s['beautyMaster'], v.specialistName ?? s['beautyAnyMaster']),
            _Line(s['beautyVisit'], '${visitTime(v.start)} – ${_clock(v.end)}'),
            _Line(s['beautyPayment'], paymentLabel(s, v)),
            if (v.cancelReason != null) _Line(s['beautyReason'], v.cancelReason!),
            _Line(s['beautyAmount'], priceOf(s, v)),
          ]);
          final services = _Card(title: s['beautyServices'], children: [
            if (v.items.isEmpty) _Line(v.title, priceOf(s, v)),
            for (final item in v.items)
              _Line('${item.title} · ${item.minutes} ${s['beautyMinutes']}',
                  '${item.priceFrom ? '${s['priceFromPrefix']} ' : ''}${formatTenge(item.price)}'),
          ]);
          final history = _Card(title: s['historyTitle'], children: [
            for (final (i, h) in data.history.indexed)
              Padding(
                key: Key('beauty-history-$i'),
                padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
                child: TwoLine(
                  beautyStatusLabel(s, h.toStatus),
                  [
                    visitTime(h.at),
                    s['beautyActor_${h.actorRole}'],
                    ?h.detail,
                  ].join(' · '),
                  bold: true,
                ),
              ),
          ]);
          return ListView(
            padding: const EdgeInsets.all(ZSpace.md),
            children: [
              Wrap(
                spacing: ZSpace.md,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(v.number, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  BeautyStatusPill(v.status),
                ],
              ),
              Text(s['beautyNoClientData'], style: mutedStyle(context)),
              const SizedBox(height: ZSpace.md),
              if (isCompactWidth(context)) ...[
                details,
                const SizedBox(height: ZSpace.md),
                services,
                const SizedBox(height: ZSpace.md),
                history,
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [details, const SizedBox(height: ZSpace.md), services],
                      ),
                    ),
                    const SizedBox(width: ZSpace.md),
                    Expanded(child: history),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }

  static String _clock(DateTime t) => '${'${t.hour}'.padLeft(2, '0')}:${'${t.minute}'.padLeft(2, '0')}';
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ZCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: ZSpace.sm),
            for (final (i, child) in children.indexed) ...[if (i > 0) const Divider(height: 1), child],
          ],
        ),
      );
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
        child: Row(
          children: [
            Expanded(child: Text(label, style: mutedStyle(context))),
            const SizedBox(width: ZSpace.sm),
            Flexible(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600))),
          ],
        ),
      );
}
