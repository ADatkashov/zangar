import 'pro_unsaved_guard.dart';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_card.dart' show hhmm;
import 'pro_comms_page.dart';
import 'pro_v31.dart';
import 'strings.dart';

/// V3.1 «Запрос переноса» (`127:202982`): the current time, the new date and start time, an optional reason and the note
/// that the company decides. It only records the request; the company moves the visit through its own reschedule flow.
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

  /// The visit as it stands, «Сегодня, 14:00».
  String _current(Strings s) {
    final now = CityTime.now();
    final slot = widget.job.slot;
    final days = DateTime(slot.year, slot.month, slot.day).difference(DateTime(now.year, now.month, now.day)).inDays;
    final day = switch (days) {
      0 => s['periodToday'],
      1 => s['periodTomorrow'],
      _ => zDayMonth(slot, s.lang),
    };
    return '$day, ${hhmm(slot)}';
  }

  Widget _picker(BuildContext context, Key key, String label, String value, VoidCallback onTap) {
    final z = ZV31.of(context);
    final radius = BorderRadius.circular(z.radiusControl);
    return ProLabeled(
      label: label,
      child: Semantics(
        button: true,
        child: InkWell(
          key: key,
          borderRadius: radius,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(borderRadius: radius, border: Border.all(color: z.controlBorder)),
            child: Text(value, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ProUnsavedGuard(
    listenable: _reason,
    isDirty: () => _reason.text.trim().isNotEmpty,
    child: ProV31(child: Builder(builder: _buildForm)),
  );

  Widget _buildForm(BuildContext context) {
    final s = Strings.of(context);
    return ProCommsPage(
      title: s['rescheduleTitle'],
      bottom: FilledButton(
        key: const Key('reschedule-send'),
        onPressed: _busy ? null : _submit,
        child: Text(_busy ? '…' : s['sendRequest'], textAlign: TextAlign.center),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          ZV31ListRow(icon: ZV31Glyph.clock, title: _current(s), subtitle: s['currentWhen']),
          const SizedBox(height: 12),
          _picker(context, const Key('reschedule-date'), s['rescheduleNewDate'], zDayMonth(_date, s.lang), _pickDate),
          const SizedBox(height: 12),
          _picker(context, const Key('reschedule-time'), s['rescheduleNewTime'], _time.format(context), _pickTime),
          const SizedBox(height: 12),
          ProLabeled(
            label: s['rescheduleReason'],
            child: TextField(
              key: const Key('reschedule-reason'),
              controller: _reason,
              minLines: 1,
              maxLines: 3,
              maxLength: 200,
              decoration: InputDecoration(errorText: _error, errorMaxLines: 2, counterText: ''),
            ),
          ),
          const SizedBox(height: 12),
          ProNotice(s['rescheduleCompanyNote']),
        ],
      ),
    );
  }
}
