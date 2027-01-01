import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../specialists/specialist_requests_api.dart';
import 'localization/moderation_v31_loc.dart';
import 'localization/wire_strings.dart';
import 'review_v31_parts.dart';
import 'wire_errors.dart';

/// One connection request and its decision (frame 127:246117). Approving verifies the specialist, rejecting needs a
/// reason and restricts the account.
class SpecialistRequestRecord extends StatefulWidget {
  const SpecialistRequestRecord({super.key, required this.api, required this.request, required this.onDecided, this.onDone});
  final SpecialistRequestsApi api;
  final ConnectionRequest request;
  final Future<void> Function() onDecided;

  /// Closes the narrow page after a decision.
  final VoidCallback? onDone;

  @override
  State<SpecialistRequestRecord> createState() => _SpecialistRequestRecordState();
}

class _SpecialistRequestRecordState extends State<SpecialistRequestRecord> {
  final _reason = TextEditingController();
  bool _busy = false;
  bool _missing = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _decide(RequestStatus decision) async {
    if (_busy) return;
    final reason = _reason.text.trim();
    if (decision == RequestStatus.rejected && reason.isEmpty) {
      setState(() => _missing = true);
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.api.decide(widget.request.id, decision, reason: decision == RequestStatus.rejected ? reason : null);
      await widget.onDecided();
      if (mounted) widget.onDone?.call();
    } on Object catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(wireErrorText(context, e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final l = ModStrings.of(context);
    final w = WireStrings.of(context);
    final c = v31Of(context);
    final open = r.status == RequestStatus.newRequest || r.status == RequestStatus.inReview;
    final manage = open && AccessScope.can(context, Perm.partnersManage);
    final specialty = r.specialty(w.lang) ?? '';
    final initials = [for (final part in r.name.split(RegExp(r'\s+')).take(2)) if (part.isNotEmpty) part.characters.first].join();
    return V31Record(
      actions: [
        if (manage)
          Wrap(
            alignment: WrapAlignment.end,
            spacing: ZSpace.sm,
            runSpacing: ZSpace.xs,
            children: [
              FilledButton(
                key: Key('spq-reject-${r.id}'),
                style: v31Button(context, foreground: c.dangerFg, background: c.dangerBg, width: 150),
                onPressed: _busy ? null : () => _decide(RequestStatus.rejected),
                child: Text(w['spqReject']),
              ),
              FilledButton.icon(
                key: Key('spq-approve-${r.id}'),
                style: v31Button(context, width: 180),
                onPressed: _busy ? null : () => _decide(RequestStatus.approved),
                icon: const Icon(Icons.check, size: 20),
                label: Text(w['spqApprove']),
              ),
            ],
          ),
      ],
      children: [
        Row(
          children: [
            ExcludeSemantics(
              child: CircleAvatar(
                radius: 28,
                backgroundColor: c.primarySoft,
                child: Text(initials.toUpperCase(), style: ZV31Text.subtitle.copyWith(color: c.onPrimarySoft)),
              ),
            ),
            const SizedBox(width: ZSpace.sm),
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: ZSpace.sm,
                runSpacing: 4,
                children: [
                  Text(r.name, style: ZV31Text.title.copyWith(color: c.ink)),
                  V31Tag(label: w.wire('spqSt', r.status.wire), tone: V31Tone.primary, icon: Icons.info_outline),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: ZSpace.md),
        if (specialty.isNotEmpty) V31Line(l['specialization'], specialty, gap: 12),
        if ((r.phone ?? '').isNotEmpty) V31Line(l['phone'], r.phone!, gap: 12),
        V31Line(l['company'], r.partnerName, gap: 12),
        if ((r.city ?? '').isNotEmpty) V31Line(l['city'], '${r.city![0].toUpperCase()}${r.city!.substring(1)}', gap: 12),
        V31Line(l['applied'], v31Moment(context, r.createdAt), gap: 12),
        if ((r.reason ?? '').isNotEmpty) V31Line(w['spqReason'], r.reason!, gap: 12),
        if (manage && r.status == RequestStatus.newRequest)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: Key('spq-review-${r.id}'),
              style: v31Button(context),
              onPressed: _busy ? null : () => _decide(RequestStatus.inReview),
              child: Text(w['spqTakeReview']),
            ),
          ),
        if (manage) ...[
          const SizedBox(height: ZSpace.md),
          Text(l['rejectReason'], style: ZV31Text.captionStrong.copyWith(color: c.inkMuted)),
          const SizedBox(height: 6),
          TextField(
            key: const Key('spq-reason'),
            controller: _reason,
            maxLength: 500,
            minLines: 1,
            maxLines: 4,
            onChanged: (_) {
              if (_missing) setState(() => _missing = false);
            },
            decoration: InputDecoration(
              hintText: l['rejectHint'],
              errorText: _missing ? l['reasonNeeded'] : null,
              counterText: '',
            ),
          ),
        ],
      ],
    );
  }
}
