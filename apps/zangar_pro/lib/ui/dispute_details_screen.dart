import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'pro_comms_page.dart';
import 'strings.dart';
import 'thread_view.dart';

/// The dispute reason in words.
String disputeReasonText(Strings s, String reason) => switch (reason) {
  'price' || 'quality' || 'no_show' || 'damage' || 'other' => s['disputeReasonText_$reason'],
  _ => s['disputeReason'],
};

/// V3.1 dispute (`127:204053`): the status, what the client wrote, the messages and the pinned answer. The decision
/// stays with ZANGAR support (Control) and appears last once it is made. The frame's «Фото» row is absent: the Pro API
/// gives no way to open dispute photos. The booked time under the status is not in the frame.
class DisputeDetailsScreen extends StatelessWidget {
  const DisputeDetailsScreen({
    super.key,
    required this.api,
    required this.dispute,
    required this.tone,
    required this.statusLabel,
  });

  final JobsApi api;
  final ProDispute dispute;
  final ZV31Tone tone;
  final String statusLabel;

  Widget _header(BuildContext context, Strings s) {
    final d = dispute;
    final slot = d.slot;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ZV31StatusTag(statusLabel, tone: tone),
        if (slot != null) ...[
          const SizedBox(height: 8),
          Text(
            formatWhen(s.lang, slot).replaceFirst(',', ' ${slot.year},'),
            key: const Key('dispute-slot'),
            style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted),
          ),
        ],
        const SizedBox(height: 12),
        ThreadEntry(title: '${s['customer']} · ${formatDay(s.lang, d.createdAt)}', body: d.description),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final d = dispute;
    final number = d.orderNumber;
    final resolution = d.resolution?.trim() ?? '';
    return ProCommsPage(
      title: number == null ? s['disputeDetailsTitle'] : s['disputeTitleNumber'].replaceAll('{n}', number),
      // The page holds the composer too: it is pinned by the thread.
      body: Builder(
        builder: (context) => ThreadView(
          style: ThreadStyle.entries,
          header: _header(context, s),
          footer: resolution.isEmpty ? null : ThreadEntry(title: s['supportReply'], body: resolution),
          load: () => api.disputeMessages(d.id),
          post: (id, body) async {
            await api.postDisputeMessage(d.id, id, body);
          },
          readOnly: !d.isOpen,
        ),
      ),
    );
  }
}
