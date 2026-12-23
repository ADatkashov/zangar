import 'pro_unsaved_guard.dart';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'pro_chrome.dart';
import 'job_fact.dart';
import 'job_status.dart' show statusLabel;
import 'strings.dart';

/// Ref 23: decline an assignment as a full screen - rose header icon and copy, a grey
/// order card, a required reason dropdown (taxonomy shared with the backend contract,
/// API 1.57.0) and an optional comment capped at 240 chars (the audit-event detail
/// column holds at most 300 chars; the mock's 0/500 counter is deliberately not copied).
/// Performs the decline itself and pops the server result back to the job screen,
/// exactly like the action confirmation screen.
class JobDeclineScreen extends StatefulWidget {
  const JobDeclineScreen({super.key, required this.api, required this.job});
  final JobsApi api;
  final Job job;

  @override
  State<JobDeclineScreen> createState() => _DeclineScreenState();
}

class _DeclineScreenState extends State<JobDeclineScreen> {
  static const _reasons = ['busy', 'far', 'specialty', 'personal', 'other'];
  String? _reason;
  final _comment = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || _reason == null) return;
    setState(() => _busy = true);
    try {
      final comment = _comment.text.trim();
      final result = await widget.api.act(
        widget.job.id,
        JobAction.decline,
        declineReason: _reason,
        declineComment: comment.isEmpty ? null : comment,
      );
      if (!mounted) return;
      Navigator.pop(context, result);
    } on JobsApiException catch (e) {
      if (!mounted) return;
      Navigator.pop(context, e);
    } catch (_) {
      if (!mounted) return;
      Navigator.pop(context, const JobsApiException(0, 'offline'));
    }
  }

  @override
  Widget build(BuildContext context) => ProUnsavedGuard(
    listenable: _comment,
    isDirty: () => _reason != null || _comment.text.trim().isNotEmpty,
    child: Builder(builder: _buildForm),
  );

  Widget _buildForm(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final job = widget.job;
    return Scaffold(
      appBar: proSubAppBar(context, s['declineScreenTitle']),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: dark
                      ? const Color(0xFF3A1A20)
                      : const Color(0xFFFDE6E4),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.event_busy_outlined,
                  color: z.danger,
                  size: 30,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s['declineTitle'],
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        color: z.ink,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s['declineBody'],
                      style: t.bodyMedium?.copyWith(color: z.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: z.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: z.outline.withValues(alpha: 0.55)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: ProPalette.tile(dark),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.build_outlined,
                        color: z.primary,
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
                          Text(
                            job.serviceTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodyMedium?.copyWith(color: z.muted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    flexibleStatusPill(job.status, statusLabel(s, job.status)),
                  ],
                ),
                const SizedBox(height: ZSpace.sm),
                JobFact(icon: Icons.location_on_outlined, value: job.address),
                const SizedBox(height: ZSpace.xs),
                JobFact(
                  icon: Icons.calendar_today_outlined,
                  value: formatSlotRange(s.lang, job.slot, job.slotEnd),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: s['declineReasonTitle'],
                  style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                TextSpan(
                  text: ' *',
                  style: t.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: z.danger,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.xs),
          PopupMenuButton<String>(
            key: const Key('decline-reason-field'),
            initialValue: _reason,
            position: PopupMenuPosition.under,
            onSelected: (v) => setState(() => _reason = v),
            itemBuilder: (_) => [
              for (final code in _reasons)
                PopupMenuItem(
                  key: Key('decline-reason-$code'),
                  value: code,
                  child: Text(s['declineProReason_$code']),
                ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: z.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: z.outline.withValues(alpha: 0.7)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _reason == null
                          ? s['declineReasonHint']
                          : s['declineProReason_$_reason'],
                      style: t.bodyLarge?.copyWith(
                        color: _reason == null ? z.muted : z.ink,
                      ),
                    ),
                  ),
                  Icon(Icons.keyboard_arrow_down, color: z.muted, size: 26),
                ],
              ),
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Text(
            s['problemComment'],
            style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: ZSpace.xs),
          TextField(
            key: const Key('decline-comment'),
            controller: _comment,
            maxLines: 3,
            maxLength: 240,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: s['declineCommentHint'],
              counterText: '',
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${_comment.text.length} / 240',
              style: t.bodySmall?.copyWith(color: z.muted),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                key: const Key('decline-confirm'),
                onPressed: _busy || _reason == null ? null : _submit,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  backgroundColor: z.danger,
                  foregroundColor: Colors.white,
                  // Before a reason is chosen the button keeps the red identity of the
                  // mock, muted: the reason stays required (backend contract).
                  disabledBackgroundColor: z.danger.withValues(alpha: 0.4),
                  disabledForegroundColor: Colors.white.withValues(alpha: 0.9),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: t.labelLarge?.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: Text(_busy ? '…' : s['declineConfirmButton']),
              ),
              const SizedBox(height: ZSpace.sm),
              OutlinedButton(
                key: const Key('decline-back'),
                onPressed: _busy ? null : () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  backgroundColor: z.card,
                  foregroundColor: z.ink,
                  side: BorderSide(color: z.outline.withValues(alpha: 0.8)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(s['cancelAction']),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
