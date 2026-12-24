import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'pro_chrome.dart';
import 'strings.dart';

/// "Сегодня, 21 янв." / "Вчера, 20 янв." / "21 янв." (the reference list rows).
String relativeDay(Strings s, DateTime t) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final d = DateTime(t.year, t.month, t.day).difference(today).inDays;
  final date = formatDay(s.lang, t);
  return switch (d) {
    0 => '${s['periodToday']}, $date',
    1 => '${s['periodTomorrow']}, $date',
    -1 => '${s['periodYesterday']}, $date',
    _ => date,
  };
}

String hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// Order row of the reference (refs 16-19): order number, service with wrench, the masked customer
/// name (B2 — Pro never sees the full identity or phone), address on the left; status pill, date and
/// time on the right; chevron.
enum ProJobCardVariant { standard, fresh, active, history }

class ProJobCard extends StatelessWidget {
  const ProJobCard({
    super.key,
    required this.job,
    required this.statusLabel,
    required this.onTap,
    this.variant = ProJobCardVariant.standard,
  });
  final ProJobCardVariant variant;
  final Job job;
  final String statusLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    switch (variant) {
      case ProJobCardVariant.fresh:
        return _FreshCard(job: job, label: statusLabel, onTap: onTap);
      case ProJobCardVariant.active:
        return _ActiveCard(job: job, label: statusLabel, onTap: onTap);
      case ProJobCardVariant.history:
        return _HistoryCard(job: job, label: statusLabel, onTap: onTap);
      case ProJobCardVariant.standard:
        break;
    }
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fresh = job.status == JobStatus.assigned;
    final bg = fresh
        ? (dark ? ProPalette.tileDark : const Color(0xFFDDF4E6))
        : z.card;
    final numberText = job.orderNumber == null ? null : '№ ${job.orderNumber}';
    final base = TextStyle(fontSize: 13.5, height: 1.25, color: z.ink);
    Widget fact(
      IconData icon,
      String text, {
      Color? color,
      bool maxOne = false,
    }) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: color ?? z.muted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              maxLines: maxOne ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              style: base,
            ),
          ),
        ],
      ),
    );
    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (numberText != null)
          Text(
            numberText,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: z.ink,
              height: 1.2,
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.build_outlined, size: 20, color: z.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  job.serviceTitle,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: z.ink,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (job.customerName != null)
          fact(Icons.person_outline, job.customerName!),
        fact(Icons.location_on_outlined, job.address),
      ],
    );
    final right = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ProStatusPill(status: job.status, label: statusLabel),
        const SizedBox(height: 4),
        fact(
          Icons.calendar_today_outlined,
          relativeDay(s, job.slot),
          maxOne: true,
        ),
        fact(Icons.schedule_outlined, hhmm(job.slot), maxOne: true),
      ],
    );
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(18),
      elevation: fresh ? 0 : 1,
      shadowColor: Colors.black.withValues(alpha: 0.12),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 10, 14),
          child: LayoutBuilder(
            builder: (context, c) {
              // Two columns (ref 16) down to a 411 dp phone; stacked only when really tight or enlarged text.
              final narrow = c.maxWidth < 330 || MediaQuery.textScalerOf(context).scale(10) > 12;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: narrow
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [left, const SizedBox(height: 8), right],
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 11, child: left),
                              const SizedBox(width: 8),
                              Expanded(flex: 9, child: right),
                            ],
                          ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    size: 28,
                    color: z.ink.withValues(alpha: 0.6),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

BoxDecoration _cardDeco(BuildContext context, {Border? border}) {
  final z = ZangarColors.of(context);
  final dark = Theme.of(context).brightness == Brightness.dark;
  return BoxDecoration(
    color: z.card,
    borderRadius: BorderRadius.circular(16),
    border: border,
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: dark ? 0.25 : 0.07),
        blurRadius: 10,
        offset: const Offset(0, 2),
      ),
    ],
  );
}

Widget _iconTile(
  BuildContext context,
  IconData icon, {
  Color? color,
  Color? bg,
}) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final z = ZangarColors.of(context);
  return Container(
    width: 52,
    height: 52,
    decoration: BoxDecoration(
      color: bg ?? (dark ? ProPalette.tileDark : const Color(0xFFD9F2E4)),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Icon(icon, size: 28, color: color ?? z.primary),
  );
}

Widget _fact(
  BuildContext context,
  IconData icon,
  String text, {
  int maxLines = 2,
}) {
  final z = ZangarColors.of(context);
  return Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 19, color: z.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13.5, height: 1.25, color: z.ink),
          ),
        ),
      ],
    ),
  );
}

TextStyle _title(BuildContext context, {double size = 16}) => TextStyle(
  fontFamily: 'Manrope',
  fontSize: size,
  fontWeight: FontWeight.w800,
  color: ZangarColors.of(context).ink,
  height: 1.25,
);

/// Ref 17: «Новые» card - icon tile, title, «Новый» pill, date and time, address, [Открыть] [Подтвердить].
/// Both buttons open the order: the confirmation dialog (and the server state machine) live on the details screen.
class _FreshCard extends StatelessWidget {
  const _FreshCard({
    required this.job,
    required this.label,
    required this.onTap,
  });
  final Job job;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final btnShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
    );
    final btnText = TextStyle(
      fontFamily: 'Manrope',
      fontSize: 14,
      fontWeight: FontWeight.w800,
    );
    return Container(
      decoration: _cardDeco(context),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, c) {
                  final pill = Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: dark
                          ? ProPalette.tileDark
                          : const Color(0xFFD9F2E4),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: z.primary,
                      ),
                    ),
                  );
                  final wide = c.maxWidth >= 300;
                  final title = Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(job.serviceTitle, style: _title(context, size: 15)),
                  );
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _iconTile(context, Icons.build_outlined),
                      const SizedBox(width: 12),
                      Expanded(
                        child: wide
                            ? title
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  pill,
                                  const SizedBox(height: 4),
                                  title,
                                ],
                              ),
                      ),
                      if (wide) ...[
                        const SizedBox(width: 8),
                        Flexible(child: pill),
                      ],
                    ],
                  );
                },
              ),
              _fact(
                context,
                Icons.calendar_today_outlined,
                '${relativeDay(s, job.slot)}   ·   ${formatTimeRange(job.slot, job.slotEnd)}',
              ),
              _fact(context, Icons.location_on_outlined, job.address),
              if (job.customerName != null)
                _fact(context, Icons.person_outline, job.customerName!),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: Key('job-open-${job.id}'),
                      onPressed: onTap,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(40),
                        foregroundColor: z.primary,
                        side: BorderSide(
                          color: z.primary.withValues(alpha: 0.6),
                        ),
                        shape: btnShape,
                        textStyle: btnText,
                      ),
                      child: Text(s['jobOpen']),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      key: Key('job-confirm-${job.id}'),
                      onPressed: onTap,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(40),
                        backgroundColor: const Color(0xFF047857),
                        foregroundColor: Colors.white,
                        shape: btnShape,
                        textStyle: btnText,
                      ),
                      child: Text(s['confirm']),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ref 18: «Активные» card - emerald left edge, status pill + number, title, time, address, one action button.
class _ActiveCard extends StatelessWidget {
  const _ActiveCard({
    required this.job,
    required this.label,
    required this.onTap,
  });
  final Job job;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (String text, IconData icon, bool tonal) = switch (job.status) {
      JobStatus.enRoute => (s['jobOpenRoute'], Icons.navigation, false),
      JobStatus.arrived => (s['start'], Icons.play_arrow_rounded, false),
      JobStatus.inProgress => (s['complete'], Icons.check_circle, true),
      JobStatus.accepted => (s['jobOpen'], Icons.chevron_right, false),
      _ => (s['jobOpen'], Icons.chevron_right, false),
    };
    final btnBg = tonal
        ? (dark ? ProPalette.tileDark : const Color(0xFFCFF0DC))
        : const Color(0xFF047857);
    final btnFg = tonal ? z.primary : Colors.white;
    return Container(
      decoration: _cardDeco(context),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 3, color: z.primary),
            Expanded(
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: ProStatusPill(
                              status: job.status,
                              label: label,
                            ),
                          ),
                          if (job.orderNumber != null) ...[
                            const Spacer(),
                            Text(
                              '№ ${job.orderNumber}',
                              style: TextStyle(
                                fontSize: 14,
                                color: z.muted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(job.serviceTitle, style: _title(context, size: 17)),
                      if (job.customerName != null)
                        _fact(context, Icons.person_outline, job.customerName!),
                      _fact(
                        context,
                        Icons.schedule_outlined,
                        '${relativeDay(s, job.slot)}, ${formatTimeRange(job.slot, job.slotEnd)}',
                        maxLines: 1,
                      ),
                      _fact(context, Icons.location_on_outlined, job.address),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 44,
                        child: FilledButton.icon(
                          key: Key('job-action-${job.id}'),
                          onPressed: onTap,
                          icon: Icon(icon, size: 22),
                          label: Text(text),
                          style: FilledButton.styleFrom(
                            backgroundColor: btnBg,
                            foregroundColor: btnFg,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            textStyle: const TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ref 19: «История» row - status-tinted icon tile, title, order number, address; result pill + date/time.
/// The price shown in the mock is not in the Pro data model (no income features), so it is omitted.
class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.job,
    required this.label,
    required this.onTap,
  });
  final Job job;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final cancelled = job.status == JobStatus.cancelled;
    final slot = '${formatDay(s.lang, job.slot)}, ${formatTimeRange(job.slot, job.slotEnd)}';
    return Container(
      decoration: _cardDeco(context),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          child: LayoutBuilder(
            builder: (context, c) {
              final narrow = c.maxWidth < 330;
              final info = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(job.serviceTitle, style: _title(context, size: 16.5)),
                  if (job.orderNumber != null)
                    Text(
                      s['orderNumberTitle'].replaceAll(
                        '{n}',
                        '${job.orderNumber}',
                      ),
                      style: TextStyle(fontSize: 13, color: z.muted),
                    ),
                  if (job.customerName != null)
                    _fact(context, Icons.person_outline, job.customerName!),
                  _fact(context, Icons.location_on_outlined, job.address),
                  if (narrow) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: ProStatusPill(status: job.status, label: label),
                    ),
                    const SizedBox(height: 4),
                    Text(slot, style: TextStyle(fontSize: 13, color: z.ink)),
                  ],
                ],
              );
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _iconTile(
                    context,
                    cancelled ? Icons.cancel_outlined : Icons.build_outlined,
                    color: cancelled ? z.danger : null,
                    bg: cancelled
                        ? (dark
                              ? const Color(0xFF3A1A20)
                              : const Color(0xFFFDE6E4))
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: info),
                  if (!narrow) ...[
                    const SizedBox(width: 6),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 130),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          ProStatusPill(status: job.status, label: label),
                          const SizedBox(height: 8),
                          Text(
                            slot,
                            textAlign: TextAlign.end,
                            style: TextStyle(fontSize: 13, color: z.ink),
                          ),
                        ],
                      ),
                    ),
                  ],
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Icon(
                      Icons.chevron_right,
                      size: 26,
                      color: z.ink.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
