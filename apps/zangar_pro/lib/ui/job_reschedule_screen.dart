import 'pro_unsaved_guard.dart';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_card.dart' show relativeDay;
import 'job_fact.dart';
import 'job_status.dart';
import 'pro_chrome.dart';
import 'strings.dart';

/// Ref 36: ask the company to move the visit, as a full screen (order card with the
/// current slot, new date/time picker rows, reason with a 0/200 counter). The company
/// decides through its normal reschedule flow; this only records the request.
class JobRescheduleScreen extends StatefulWidget {
  const JobRescheduleScreen({super.key, required this.api, required this.job});
  final JobsApi api;
  final Job job;

  @override
  State<JobRescheduleScreen> createState() => _JobRescheduleScreenState();
}

class _JobRescheduleScreenState extends State<JobRescheduleScreen> {
  late DateTime _date = _initialDate();

  /// The day after the order's slot, but never in the past for an overdue order.
  DateTime _initialDate() {
    final now = CityTime.now();
    final afterSlot = DateTime(widget.job.slot.year, widget.job.slot.month, widget.job.slot.day + 1);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    return afterSlot.isAfter(tomorrow) ? afterSlot : tomorrow;
  }
  TimeOfDay _time = const TimeOfDay(hour: 10, minute: 0);
  final _reason = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  String _iso() {
    return CityTime.toWire(DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute));
  }

  Future<void> _pickDate() async {
    final now = CityTime.now();
    // An order booked further ahead than two months keeps its range after a nearer date was picked.
    var last = now.add(const Duration(days: 60));
    for (final d in [_initialDate(), _date]) {
      if (d.isAfter(last)) last = d;
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: now,
      lastDate: last,
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null && mounted) setState(() => _time = picked);
  }

  Future<void> _submit() async {
    if (_busy) return;
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.rescheduleRequest(
        widget.job.id,
        requestedSlotIso: _iso(),
        reason: _reason.text,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = s['requestFailed'];
        });
      }
    }
  }

  Widget _pickerRow(
    BuildContext context,
    Key key,
    IconData icon,
    String label,
    String value,
    VoidCallback onTap,
  ) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: z.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: z.outline.withValues(alpha: 0.6)),
        ),
        child: Row(
          children: [
            Icon(icon, color: z.primary, size: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: t.bodySmall?.copyWith(color: z.muted)),
                  Text(
                    value,
                    style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: z.muted, size: 24),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ProUnsavedGuard(
    listenable: _reason,
    isDirty: () => _reason.text.trim().isNotEmpty,
    child: Builder(builder: _buildForm),
  );

  Widget _buildForm(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final job = widget.job;
    return Scaffold(
      appBar: proSubAppBar(
        context,
        s['rescheduleTitle'],
        subtitle: s['rescheduleSubtitle'],
      ),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          ZCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: z.primary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.build,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            job.orderNumber == null
                                ? job.serviceTitle
                                : s['orderNumberTitle'].replaceAll(
                                    '{n}',
                                    job.orderNumber!,
                                  ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (job.orderNumber != null)
                            Text(
                              job.serviceTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    flexibleStatusPill(job.status, statusLabel(s, job.status)),
                  ],
                ),
                const SizedBox(height: ZSpace.sm),
                JobLine(icon: Icons.location_on_outlined, value: job.address),
                const SizedBox(height: ZSpace.xs),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 17,
                      color: z.muted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${s['currentWhen']}:',
                            style: t.bodySmall?.copyWith(color: z.muted),
                          ),
                          Text(
                            formatSlotRange(s.lang, job.slot, job.slotEnd),
                            style: t.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Text(
            s['rescheduleNewWhen'],
            style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: ZSpace.xs),
          _pickerRow(
            context,
            const Key('reschedule-date'),
            Icons.calendar_month_outlined,
            s['rescheduleNewDate'],
            relativeDay(s, _date),
            _pickDate,
          ),
          const SizedBox(height: ZSpace.sm),
          _pickerRow(
            context,
            const Key('reschedule-time'),
            Icons.schedule,
            s['rescheduleNewTime'],
            _time.format(context),
            _pickTime,
          ),
          const SizedBox(height: ZSpace.md),
          Text(
            s['rescheduleReason'],
            style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: ZSpace.xs),
          TextField(
            key: const Key('reschedule-reason'),
            controller: _reason,
            maxLines: 2,
            maxLength: 200,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(errorText: _error, counterText: ''),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${_reason.text.length}/200',
              style: t.bodySmall?.copyWith(color: z.muted),
            ),
          ),
          const SizedBox(height: ZSpace.md),
          FilledButton.icon(
            key: const Key('reschedule-send'),
            onPressed: _busy ? null : _submit,
            icon: const Icon(Icons.send, size: 20),
            label: Text(_busy ? '…' : s['sendRequest']),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          FilledButton(
            key: const Key('reschedule-cancel'),
            onPressed: () => Navigator.pop(context, false),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              backgroundColor: z.skeleton,
              foregroundColor: z.ink,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(s['cancelAction']),
          ),
        ],
      ),
    );
  }
}
