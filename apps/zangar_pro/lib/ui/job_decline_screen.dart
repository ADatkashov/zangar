import 'job_action_bar.dart' show footScrolls;
import 'job_decline_action_bar.dart';
import 'pro_unsaved_guard.dart';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'pro_chrome.dart';
import 'strings.dart';

/// Decline an assignment as a full screen (Figma V3.1 `127:202659`): what happens, one required reason (taxonomy
/// shared with the backend contract, API 1.57.0) and an optional comment. The comment is capped because the
/// audit-event detail column holds at most 300 characters.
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
  static const _commentLimit = 240;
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
    final z = ZangarColors.of(context);
    final number = widget.job.orderNumber;
    final heading = TextStyle(fontFamily: 'Manrope', fontSize: 18, fontWeight: FontWeight.w800, color: z.ink);
    final scrolls = footScrolls(context);
    final bar = DeclineActionBar(busy: _busy, canConfirm: _reason != null, onConfirm: _submit);
    return Scaffold(
      appBar: proSubAppBar(context, s['declineScreenTitle']),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(
            number == null ? s['declineNoticePlain'] : s['declineNotice'].replaceAll('{n}', number),
            style: TextStyle(fontSize: 15, color: z.muted, height: 1.35),
          ),
          const SizedBox(height: ZSpace.md),
          Text(s['declineReasonTitle'], style: heading),
          const SizedBox(height: ZSpace.xs),
          RadioGroup<String>(
            groupValue: _reason,
            onChanged: (v) => setState(() => _reason = v),
            child: Column(
              children: [
                for (final code in _reasons)
                  RadioListTile<String>(
                    key: Key('decline-reason-$code'),
                    value: code,
                    contentPadding: EdgeInsets.zero,
                    title: Text(s['declineProReason_$code']),
                  ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          Text(s['problemComment'], style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: z.muted)),
          const SizedBox(height: ZSpace.xs),
          TextField(
            key: const Key('decline-comment'),
            controller: _comment,
            minLines: 1,
            maxLines: 4,
            maxLength: _commentLimit,
            decoration: InputDecoration(
              hintText: s['declineCommentHint'],
              helperText: s['declineCommentLimit'].replaceAll('{n}', '$_commentLimit'),
              counterText: '',
            ),
          ),
          if (scrolls) bar,
        ],
      ),
      bottomNavigationBar: scrolls ? null : bar,
    );
  }
}
