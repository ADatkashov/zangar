import 'pro_unsaved_guard.dart';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_fact.dart';
import 'job_status.dart';
import 'pro_chrome.dart';
import 'strings.dart';

/// Ref 35: report a problem on site as a full screen (order card, rose banner, reason
/// radio cards, comment with a 0/500 counter). Photo attach is not wired for Pro problem
/// reports on the backend (the endpoint creates the support request server-side), so the
/// mock's photo row is deliberately absent rather than a dead button.
class JobProblemScreen extends StatefulWidget {
  const JobProblemScreen({super.key, required this.api, required this.job});
  final JobsApi api;
  final Job job;

  @override
  State<JobProblemScreen> createState() => _JobProblemScreenState();
}

class _JobProblemScreenState extends State<JobProblemScreen> {
  String _reason = 'materials';
  final _comment = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final s = Strings.of(context);
    final comment = _comment.text.trim();
    if (comment.length < 5) {
      setState(() => _error = s['messageTooShort']);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.problemReport(
        widget.job.id,
        reasonCode: _reason,
        comment: comment,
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

  @override
  Widget build(BuildContext context) => ProUnsavedGuard(
    listenable: _comment,
    isDirty: () => _reason != 'materials' || _comment.text.trim().isNotEmpty,
    child: Builder(builder: _buildForm),
  );

  Widget _buildForm(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final job = widget.job;
    return Scaffold(
      appBar: proSubAppBar(context, s['problemScreenTitle']),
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
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: ProPalette.tile(dark),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.build_outlined,
                        color: z.primary,
                        size: 24,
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
                              style: t.bodyMedium?.copyWith(color: z.muted),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ProStatusPill(
                      status: job.status,
                      label: statusLabel(s, job.status),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.sm),
                JobFact(
                  icon: Icons.calendar_today_outlined,
                  value: formatSlotRange(s.lang, job.slot, job.slotEnd),
                ),
                const SizedBox(height: ZSpace.xs),
                JobFact(icon: Icons.location_on_outlined, value: job.address),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF3A1A20) : const Color(0xFFFDE6E4),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: z.danger,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.error_outline,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['problemTitle'],
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: z.ink,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        s['problemBannerBody'],
                        style: TextStyle(
                          fontSize: 12.5,
                          color: z.ink,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Text(
            s['problemReason'],
            style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: ZSpace.xs),
          for (final code in const [
            'materials',
            'volume',
            'technical',
            'access',
            'other',
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: InkWell(
                key: Key('problem-reason-$code'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _reason = code),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _reason == code
                        ? z.primary.withValues(alpha: 0.08)
                        : z.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _reason == code
                          ? z.primary
                          : z.outline.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _reason == code ? z.primary : z.outline,
                            width: 2,
                          ),
                        ),
                        child: _reason == code
                            ? Center(
                                child: Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: z.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          s['reason_$code'],
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Text(
            s['problemComment'],
            style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: ZSpace.xs),
          TextField(
            key: const Key('problem-comment'),
            controller: _comment,
            maxLines: 3,
            maxLength: 500,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: s['problemCommentHint'],
              errorText: _error,
              counterText: '',
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${_comment.text.length}/500',
              style: t.bodySmall?.copyWith(color: z.muted),
            ),
          ),
          const SizedBox(height: ZSpace.md),
          FilledButton.icon(
            key: const Key('problem-send'),
            onPressed: _busy ? null : _submit,
            icon: const Icon(Icons.send, size: 20),
            label: Text(_busy ? '…' : s['sendRequest']),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          FilledButton(
            key: const Key('problem-cancel'),
            onPressed: () => Navigator.pop(context, false),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(42),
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
