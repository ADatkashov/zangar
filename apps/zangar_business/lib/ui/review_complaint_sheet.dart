import 'package:flutter/services.dart' show TextInputFormatter;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/review_complaints_api.dart';
import 'strings.dart';

/// Reason codes of `POST /partner/reviews/{id}/complaints`.
const reviewComplaintReasons = ['inaccurate', 'abusive', 'not_real', 'not_order', 'extortion', 'other'];

/// What the server said to a filing: the new complaint [number], or null when one is already open.
typedef ComplaintAnswer = ({String? number});

/// The complaint control under one review: the action, or the server's answer to it.
class ReviewComplaintAction extends StatelessWidget {
  const ReviewComplaintAction({super.key, required this.reviewId, required this.answer, required this.onComplain});
  final String reviewId;
  final ComplaintAnswer? answer;
  final VoidCallback onComplain;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final filed = answer;
    if (filed != null) {
      final number = filed.number;
      return Padding(
        padding: const EdgeInsets.only(top: ZSpace.sm),
        child: Text(
          number == null ? s['reviewReportOpen'] : s['reviewReportSent'].replaceFirst('{n}', number),
          key: Key('review-complaint-state-$reviewId'),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted),
        ),
      );
    }
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: TextButton.icon(
        key: Key('review-report-$reviewId'),
        onPressed: onComplain,
        icon: const Icon(Icons.flag_outlined),
        label: Text(s['reviewReport']),
      ),
    );
  }
}

/// Asks for the reason and files the complaint; null when the user backed out.
Future<ComplaintAnswer?> showReviewComplaint(BuildContext context, {required ReviewComplaintsApi api, required String reviewId}) =>
    showModalBottomSheet<ComplaintAnswer>(
      context: context,
      isScrollControlled: true,
      // A drag would drop the server's answer while a request is in flight.
      enableDrag: false,
      useSafeArea: true,
      builder: (_) => _ComplaintSheet(api: api, reviewId: reviewId),
    );

/// The server limits UTF-16 units; [TextField.maxLength] counts characters, so an emoji would pass it.
final _withinServerLimit = TextInputFormatter.withFunction((old, value) => value.text.length > 500 ? old : value);

class _ComplaintSheet extends StatefulWidget {
  const _ComplaintSheet({required this.api, required this.reviewId});
  final ReviewComplaintsApi api;
  final String reviewId;

  @override
  State<_ComplaintSheet> createState() => _ComplaintSheetState();
}

class _ComplaintSheetState extends State<_ComplaintSheet> {
  final _comment = TextEditingController();
  String? _reason;
  bool _busy = false;
  String? _errorKey;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _errorKey = null;
    });
    try {
      final number = await widget.api.complain(widget.reviewId, reason: _reason!, comment: _comment.text);
      if (mounted) Navigator.pop<ComplaintAnswer>(context, (number: number));
    } catch (e) {
      if (!mounted) return;
      final code = e is OrdersApiException ? e.code : '';
      if (code == 'complaint_open') {
        Navigator.pop<ComplaintAnswer>(context, (number: null));
        return;
      }
      setState(() {
        _busy = false;
        _errorKey = _errorFor(e, code);
      });
    }
  }

  static String _errorFor(Object error, String code) => switch (code) {
        'review_not_found' => 'reviewReportGone',
        'insufficient_role' => 'reviewReportRole',
        _ => isOfflineError(error) ? 'offlineBody' : 'reviewReportFailed',
      };

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final errorKey = _errorKey;
    return PopScope(
      canPop: !_busy,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.md + MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s['reviewReportTitle'], style: theme.textTheme.titleLarge),
              const SizedBox(height: ZSpace.xs),
              Text(s['reviewReportBody']),
              const SizedBox(height: ZSpace.md),
              Text(s['reviewReportReason'], style: theme.textTheme.titleMedium),
              RadioGroup<String>(
                groupValue: _reason,
                onChanged: (value) {
                  if (!_busy) setState(() => _reason = value);
                },
                child: Column(children: [
                  for (final reason in reviewComplaintReasons)
                    RadioListTile<String>(
                      key: Key('review-reason-$reason'),
                      contentPadding: EdgeInsets.zero,
                      value: reason,
                      title: Text(s['reviewReason.$reason']),
                    ),
                ]),
              ),
              TextField(
                key: const Key('review-report-comment'),
                controller: _comment,
                enabled: !_busy,
                maxLength: 500,
                inputFormatters: [_withinServerLimit],
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(labelText: s['reviewReportComment']),
              ),
              if (errorKey != null) ...[
                Text(s[errorKey], key: const Key('review-report-error'), style: TextStyle(color: theme.colorScheme.error)),
                const SizedBox(height: ZSpace.sm),
              ],
              FilledButton(
                key: const Key('review-report-send'),
                onPressed: _busy || _reason == null ? null : _send,
                child: _busy
                    ? const SizedBox.square(dimension: ZSpace.lg, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(s['reviewReportSend']),
              ),
              TextButton(
                key: const Key('review-report-cancel'),
                onPressed: _busy ? null : () => Navigator.pop(context),
                child: Text(s['cancel']),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
