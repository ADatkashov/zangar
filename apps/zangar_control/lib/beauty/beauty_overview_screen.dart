import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/control_section.dart';
import '../ui/amount_format.dart';
import '../ui/people_v31.dart';
import '../ui/strings.dart';
import 'beauty_cities.dart';
import 'beauty_kit.dart';
import 'beauty_metrics.dart';
import 'beauty_salon_form.dart';

/// Statuses of a visit that is still ahead or going on.
const _activeStatuses = ['pending', 'confirmed', 'assigned', 'accepted', 'in_progress'];

/// The period summary and the last week by day.
typedef _Overview = (ControlSummary, List<BeautyDayFigures>?);

/// Dashboard of the direction (V3.1 127:247710). The figures are those of the server's default period, the last 30
/// days by visit date. The weekly chart is left out when the analytics cannot be read.
class BeautyOverviewScreen extends StatefulWidget {
  const BeautyOverviewScreen({
    super.key,
    required this.api,
    required this.go,
    required this.canReadOrders,
    required this.canModerate,
    this.cities,
  });
  final BeautyControlApi api;
  final ValueChanged<ControlSection> go;
  final bool canReadOrders;
  final bool canModerate;
  final BeautyCities? cities;

  @override
  State<BeautyOverviewScreen> createState() => _BeautyOverviewScreenState();
}

class _BeautyOverviewScreenState extends State<BeautyOverviewScreen> {
  int _version = 0;

  Future<_Overview> _load() async {
    final now = CityTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final summary = await widget.api.summary();
    List<BeautyDayFigures>? week;
    try {
      week = (await widget.api.analytics(from: today.subtract(const Duration(days: 6)), to: today)).days;
    } on BeautyException {
      week = null; // The chart is secondary: the figures above must not disappear with it.
    }
    return (summary, week);
  }

  Future<void> _register() async {
    final created = await openBeautySalonForm(context, widget.api, widget.cities);
    if (created == true && mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) => PeopleTheme(
        builder: (context) => BeautyLoad<_Overview>(
          version: _version,
          load: _load,
          builder: (context, data, _) => _page(context, data.$1, data.$2),
        ),
      );

  Widget _page(BuildContext context, ControlSummary data, List<BeautyDayFigures>? week) {
    final s = Strings.of(context);
    final chart = week == null
        ? null
        : BeautyBars(
            title: s['beautyWeek'],
            bars: [for (final day in week) (label: s['beautyWd${day.date.weekday}'], value: day.appointments)],
          );
    final attention = _attention(context, data);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _banner(context),
        const SizedBox(height: 16),
        _figures(context, data),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, bounds) => bounds.maxWidth < 900 || chart == null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (chart != null) ...[chart, const SizedBox(height: 16)],
                    attention,
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Expanded(child: chart), const SizedBox(width: 16), SizedBox(width: 360, child: attention)],
                ),
        ),
      ],
    );
  }

  Widget _banner(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Container(
      key: const Key('beauty-banner'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: z.primarySoft, borderRadius: BorderRadius.circular(z.radiusControl)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 20, color: z.onPrimarySoft),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s['beautyInactiveTitle'], style: ZV31Text.captionStrong.copyWith(color: z.onPrimarySoft)),
                Text(s['beautyInactiveBody'], style: ZV31Text.caption.copyWith(color: z.onPrimarySoft)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _figures(BuildContext context, ControlSummary data) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final active = _activeStatuses.fold(0, (n, status) => n + (data.byStatus[status] ?? 0));
    return PKpiRow(
      tiles: [
        PKpi(
          key: const Key('beauty-kpi-active'),
          label: s['beautyHeroActive'],
          value: groupAmount(active),
          hint: s['beautyByVisitDate'],
        ),
        PKpi(
          key: const Key('beauty-kpi-pending'),
          label: s['beautyStatus_pending'],
          value: groupAmount(data.byStatus['pending'] ?? 0),
          color: z.warningFg,
        ),
        PKpi(key: const Key('beauty-kpi-revenue'), label: s['beautyRevenue'], value: formatTenge(data.revenue), hint: s['beautyFor30']),
        PKpi(
          key: const Key('beauty-kpi-no-show'),
          label: s['beautyStatus_no_show'],
          value: groupAmount(data.byStatus['no_show'] ?? 0),
          color: z.dangerFg,
        ),
      ],
    );
  }

  Widget _attention(BuildContext context, ControlSummary data) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final title = ZV31Text.subtitle.copyWith(color: z.ink);
    return PCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['beautyAttention'], style: title),
          const SizedBox(height: 8),
          for (final (id, label, count, section, icon) in [
            ('reviews', 'beautyUnpublished', data.unpublishedReviews, ControlSection.reviews, Icons.star_outline),
            ('salons', 'beautyRestrictedSalons', data.suspendedSalons, ControlSection.business, Icons.apartment),
            ('specialists', 'beautyRestrictedSpecialists', data.suspendedSpecialists, ControlSection.business, Icons.person_outline),
            ('services', 'beautyRestrictedServices', data.suspendedServices, ControlSection.business, Icons.receipt_long_outlined),
          ])
            _attentionRow(context, id, s[label], groupAmount(count), icon, widget.canReadOrders ? () => widget.go(section) : null),
          if (widget.canModerate || widget.canReadOrders) ...[
            const SizedBox(height: 8),
            Text(s['beautyQuickActions'], style: title),
            const SizedBox(height: 8),
          ],
          if (widget.canModerate)
            OutlinedButton.icon(
              key: const Key('beauty-quick-register'),
              style: outlineButton(context),
              onPressed: _register,
              icon: const Icon(Icons.add),
              label: Text(s['beautyRegister']),
            ),
          if (widget.canReadOrders)
            TextButton.icon(
              key: const Key('beauty-quick-appointments'),
              style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
              onPressed: () => widget.go(ControlSection.orders),
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(s['beautyOpenAppointments']),
            ),
        ],
      ),
    );
  }

  Widget _attentionRow(BuildContext context, String id, String label, String count, IconData icon, VoidCallback? onTap) {
    final z = ZV31.of(context);
    return InkWell(
      key: Key('beauty-attention-$id'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(z.radiusControl),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
              child: Icon(icon, size: 20, color: z.ink),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                  Text(count, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                ],
              ),
            ),
            if (onTap != null) Icon(Icons.chevron_right, color: z.inkMuted),
          ],
        ),
      ),
    );
  }
}
