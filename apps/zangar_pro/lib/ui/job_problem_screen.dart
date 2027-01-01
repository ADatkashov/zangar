import 'pro_unsaved_guard.dart';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'pro_comms_page.dart';
import 'pro_v31.dart';
import 'strings.dart';

/// V3.1 «Сообщить о проблеме» (`127:202993`): why, and a comment of 5 to 500 characters. The endpoint creates the
/// support request on the server; it takes no photo, and the frame draws none.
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
    child: ProV31(child: Builder(builder: _buildForm)),
  );

  Widget _reasonRow(BuildContext context, String code, Strings s) {
    final z = ZV31.of(context);
    final chosen = _reason == code;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: chosen,
      child: InkWell(
        key: Key('problem-reason-$code'),
        borderRadius: BorderRadius.circular(z.radiusControl),
        onTap: () => setState(() => _reason = code),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: chosen ? z.primary : z.controlBorder, width: chosen ? 7 : 2),
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(child: Text(s['reason_$code'], style: ZV31Text.body.copyWith(color: z.ink))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return ProCommsPage(
      title: s['problemScreenTitle'],
      bottom: FilledButton(
        key: const Key('problem-send'),
        onPressed: _busy ? null : _submit,
        child: Text(_busy ? '…' : s['threadSend'], textAlign: TextAlign.center),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Text(s['problemBannerBody'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
          const SizedBox(height: 16),
          Semantics(
            header: true,
            child: Text(s['problemReason'], style: ZV31Text.section.copyWith(color: z.ink)),
          ),
          const SizedBox(height: 14),
          for (final code in const ['materials', 'volume', 'technical', 'access', 'other']) _reasonRow(context, code, s),
          const SizedBox(height: 4),
          ProLabeled(
            label: s['problemComment'],
            child: TextField(
              key: const Key('problem-comment'),
              controller: _comment,
              minLines: 1,
              maxLines: 4,
              maxLength: 500,
              decoration: InputDecoration(
                hintText: s['problemCommentHint'],
                errorText: _error,
                errorMaxLines: 2,
                counterText: '',
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(s['problemCommentRule'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        ],
      ),
    );
  }
}
