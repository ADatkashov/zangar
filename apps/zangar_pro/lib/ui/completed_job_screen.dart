import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'estimate_parts.dart';
import 'job_chat.dart';
import 'job_payment_card.dart';
import 'pro_chrome.dart';
import 'strings.dart';

/// V3.1 «Оплата заказа», shown right after completion: the server's amount and payment state, then back to the orders.
class CompletedJobScreen extends StatelessWidget {
  const CompletedJobScreen({super.key, required this.job, required this.api});
  final Job job;
  final JobsApi api;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return DockedScaffold(
      appBar: proV31BackAppBar(context, s['payTitle'], backKey: const Key('job-back')),
      actions: [
        FilledButton(key: const Key('job-done-orders'), onPressed: () => Navigator.of(context).pop(), child: Text(s['toOrders'])),
        TextButton(
          key: const Key('job-done-home'),
          onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
          child: Text(s['toHome']),
        ),
      ],
      children: [
        Semantics(liveRegion: true, child: Text(
          s['jobDoneTitle'],
          key: const Key('job-done-title'),
          style: ZV31Text.subtitle.copyWith(color: ZV31.of(context).ink),
        )),
        const SizedBox(height: 12),
        JobPaymentCard(api: api, job: job, flat: true),
        JobChatEntry(api: api, job: job),
      ],
    );
  }
}
