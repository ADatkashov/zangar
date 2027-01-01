import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_maps.dart';
import 'job_card.dart' show hhmm;
import 'job_chat.dart';
import 'job_work_rows.dart';
import 'job_payment_card.dart';
import 'job_status.dart';
import 'pro_kit.dart';
import 'pro_navigation.dart';
import 'pro_v31.dart';
import 'strings.dart';

/// V3.1 «Отчёт по заказу» of a completed job, in the frame's order: status, what was done, when and where, the work
/// photos, the stages and comment, the estimate and payment, the chat. The frame's problem row is not drawn: the server
/// takes a problem report only while a job is active.
class JobReportView extends StatelessWidget {
  const JobReportView({super.key, required this.api, required this.job, required this.photos, required this.onOpen, this.estimates});
  final JobsApi api;
  final Job job;
  final List<JobPhoto> photos;
  final ValueChanged<PhotoKind> onOpen;

  /// The job's estimates, shown on the money screen.
  final Widget? estimates;

  @override
  Widget build(BuildContext context) => ProV31(child: Builder(builder: _report));

  /// «30 декабря, 14:00–15:40»; one time when the slot has no end.
  String _when(Strings s) {
    final end = job.slotEnd;
    final time = end == null ? hhmm(job.slot) : '${hhmm(job.slot)}–${hhmm(end)}';
    return '${formatDayLong(s.lang, job.slot)}, $time';
  }

  Widget _report(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final where = [job.address, ?job.customerName].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ZV31StatusTag(key: const Key('job-status'), statusLabel(s, job.status), tone: ZV31Tone.success),
        ),
        const SizedBox(height: 12),
        Text(job.serviceTitle, style: ZV31Text.title.copyWith(color: z.ink)),
        const SizedBox(height: 4),
        ZV31ListRow(
          key: hasDestination(job) ? const Key('map-show') : null,
          leading: const _RowIcon(Icons.calendar_today_outlined),
          title: _when(s),
          subtitle: where,
          showChevron: false,
          onTap: hasDestination(job) ? () => openJobMap(context, job, MapAction.show) : null,
        ),
        const SizedBox(height: 12),
        JobPhotosRow(photos: photos, onOpen: onOpen, title: s['reportPhotos']),
        StagesRow(api: api, job: job, reportOnly: true),
        const SizedBox(height: 12),
        _MoneyRow(api: api, job: job, estimates: estimates),
        // The chat package draws its own entry and hides it when there is nothing to read.
        JobChatEntry(key: const ValueKey('job-chat-entry'), api: api, job: job),
      ],
    );
  }
}

/// «Смета и оплата»: the server's amount and whether its receipt is confirmed; the row opens the payment.
class _MoneyRow extends StatefulWidget {
  const _MoneyRow({required this.api, required this.job, this.estimates});
  final JobsApi api;
  final Job job;
  final Widget? estimates;

  @override
  State<_MoneyRow> createState() => _MoneyRowState();
}

class _MoneyRowState extends State<_MoneyRow> {
  OrderPayment? _data;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await jobPaymentsOf(widget.api)!.payment(widget.job.id);
      if (mounted) {
        setState(() {
          _data = data;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _data = null;
          _failed = true;
        });
      }
    }
  }

  String _summary(Strings s) {
    if (_failed) return s['payLoadFailed'];
    final data = _data;
    if (data == null) return '…';
    final amount = data.amountTenge ?? data.payment?.amountTenge;
    if (amount == null) return s['payNoAmountTitle'];
    final state = switch (data.payment?.status) {
      PaymentStatus.succeeded => 'reportPaid',
      PaymentStatus.refunded || PaymentStatus.partiallyRefunded => 'reportRefunded',
      _ => 'reportUnpaid',
    };
    return '${ProKit.money(amount)} · ${s[state]}';
  }

  Future<void> _open() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ProV31(
          child: Scaffold(
            appBar: proSubAppBar(context, Strings.of(context)['reportMoney'], centered: true),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              children: [
                JobPaymentCard(api: widget.api, job: widget.job, flat: true),
                ?widget.estimates,
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return RealtimeRefresh(
      topics: const {RealtimeTopics.payment, RealtimeTopics.order},
      bookingId: widget.job.id,
      onRefresh: _load,
      child: ZV31ListRow(
        key: const Key('job-money'),
        leading: const _RowIcon(Icons.receipt_long_outlined),
        title: s['reportMoney'],
        subtitle: _summary(s),
        onTap: _open,
      ),
    );
  }
}

/// One row that opens the before and after photos, with their server counts.
class JobPhotosRow extends StatelessWidget {
  const JobPhotosRow({super.key, required this.photos, required this.onOpen, this.title});
  final List<JobPhoto> photos;
  final ValueChanged<PhotoKind> onOpen;
  final String? title;

  int _count(PhotoKind kind) => photos.where((p) => p.kind == kind && p.status == PhotoStatus.uploaded).length;

  @override
  Widget build(BuildContext context) => ProV31(
    child: Builder(
      builder: (context) {
        final s = Strings.of(context);
        return KeyedSubtree(
          key: const Key('job-photos-entry'),
          child: ZV31ListRow(
            key: const Key('photo-kind-before'),
            leading: const _RowIcon(Icons.photo_camera_outlined),
            title: title ?? s['todayPhotosRow'],
            subtitle: s['todayPhotosCounts']
                .replaceFirst('{b}', '${_count(PhotoKind.before)}')
                .replaceFirst('{a}', '${_count(PhotoKind.after)}'),
            onTap: () => onOpen(PhotoKind.before),
          ),
        );
      },
    ),
  );
}

class _RowIcon extends StatelessWidget {
  const _RowIcon(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusThumb)),
      child: Icon(icon, size: 20, color: z.ink),
    );
  }
}
