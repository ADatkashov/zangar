import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../booking/scope.dart';
import '../orders/orders_models.dart' show OrderDispute;
import '../shell/scope.dart';
import '../shell/support_center.dart' show SupportCategory, SupportRequest;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDayShort, formatTime;
import 'threads_api.dart';
import 'dispute_header.dart';
import 'dispute_transcript.dart';
import 'thread_view.dart';

/// Ref 17 "Детали спора": the order, the dispute description and the message thread with Control.
/// The reference also shows the master in the thread; the contract thread is customer <-> Control
/// (a pro-authored row, if the server ever sends one, renders with the specialist label), and the
/// stepper steps are derived only from the dispute status/resolution — intermediate facts are not invented.
class DisputeThreadScreen extends StatefulWidget {
  const DisputeThreadScreen({
    super.key,
    required this.bookingId,
    required this.dispute,
    required this.orderNumber,
    required this.serviceTitle,
    this.imageUrl,
  });
  final String bookingId;
  final OrderDispute dispute;
  final String orderNumber;
  final String serviceTitle;
  final String? imageUrl;

  @override
  State<DisputeThreadScreen> createState() => _DisputeThreadScreenState();
}

class _DisputeThreadScreenState extends State<DisputeThreadScreen> {
  late String _status = widget.dispute.status;
  String? _description;
  String? _resolution;
  String? _reason;

  /// The withdraw button waits for the list: only there is it said who opened the report.
  bool _mine = false;
  bool _byBusiness = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadInfo());
  }

  /// The order detail carries only a dispute brief (id/reason/status); the description and the resolution
  /// come from the disputes list. If that call fails the brief is still shown honestly.
  Future<void> _loadInfo() async {
    try {
      final list = await BookingScope.of(context).api
          .disputes(widget.bookingId);
      final d = list.where((x) => x.id == widget.dispute.id).firstOrNull;
      if (mounted && d != null) {
        setState(() {
          _description = d.description;
          _resolution = d.resolution;
          _status = d.status.name;
          _reason = d.reason.name;
          _byBusiness = d.byBusiness;
          _mine = !d.byBusiness;
        });
      }
    } on Object {
      // The brief from the order remains the source shown.
    }
  }

  @override
  Widget build(BuildContext context) {
    return RealtimeRefresh(topics: const {RealtimeTopics.order}, bookingId: widget.bookingId, onRefresh: _loadInfo, child: ThreadView(
      ref: DisputeThreadRef(widget.bookingId, widget.dispute.id),
      titleKey: 'thDisputeTitle',
      canPost: _status == 'open',
      showCancelDispute: _status == 'open' && _mine,
      onCancelled: () => setState(() => _status = 'cancelled'),
      addMessageAction: true,
      bodyBuilder: (context, ctl) => DisputeTranscript(ctl: ctl, description: _description, byBusiness: _byBusiness),
      header: DisputeHeader(
        serviceTitle: widget.serviceTitle,
        orderNumber: widget.orderNumber,
        imageUrl: widget.imageUrl,
        status: _status,
        reason: _reason ?? widget.dispute.reason,
        resolution: _resolution,
      ),
    ));
  }
}

/// A support request (V3.1 127:104559): its status and the correspondence. The opening message is the request
/// itself (the server keeps it outside the thread); a customer reply reopens the request.
class SupportThreadScreen extends StatelessWidget {
  const SupportThreadScreen({super.key, required this.request});
  final SupportRequest request;

  String _categoryLabel(Strings s, SupportCategory c) => switch (c) {
    SupportCategory.order => s['supportCatOrder'],
    SupportCategory.payment => s['supportCatPayment'],
    SupportCategory.app => s['supportCatApp'],
    SupportCategory.other => s['supportCatOther'],
  };

  /// The request's status changes when Control answers: shown from the support list, re-read on chat signals.
  @override
  Widget build(BuildContext context) {
    final center = context.dependOnInheritedWidgetOfExactType<ShellScope>()?.support;
    if (center == null) return _view(context, request);
    return RealtimeRefresh(
      topics: const {RealtimeTopics.chat},
      onRefresh: center.load,
      child: ListenableBuilder(
        listenable: center,
        builder: (context, _) => _view(context, center.items.where((r) => r.id == request.id).firstOrNull ?? request),
      ),
    );
  }

  Widget _view(BuildContext context, SupportRequest request) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final shortId = request.id.length > 8 ? request.id.substring(0, 8) : request.id;
    final answeredAt = request.repliedAt ?? request.createdAt;
    return ThreadView(
      ref: SupportThreadRef(request.id),
      titleKey: 'thSupportMessages',
      titleOverride: s['thAppealTitle'].replaceAll('{n}', shortId),
      footerBanner: request.answered
          ? _SupportNote(
              key: const Key('support-thread-closed'),
              icon: Icons.check_rounded,
              text: '${s['supportAppealClosed']}. ${s['thResolvedAt']} ${formatDayShort(s.lang, answeredAt)} ${answeredAt.year}, ${formatTime(answeredAt)}',
            )
          : null,
      bottomNote: request.answered
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: _SupportNote(key: const Key('support-thread-note'), icon: Icons.info_outline_rounded, text: s['thReplyHere']),
            ),
      header: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              key: const Key('support-thread-status'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: request.answered ? z.successBg : z.primarySoft, borderRadius: BorderRadius.circular(z.radiusTag)),
              child: Text(
                request.answered ? s['supportAppealClosed'] : s['supportAppealOpen'],
                style: ZV31Text.microStrong.copyWith(color: request.answered ? z.successFg : z.onPrimarySoft),
              ),
            ),
            Text(_categoryLabel(s, request.category), key: const Key('support-thread-category'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ],
        ),
      ),
      opening: ThreadMessage.opening(id: 'opening-${request.id}', body: request.message, createdAt: request.createdAt),
    );
  }
}

/// The tinted line with an icon that says what happens with a request.
class _SupportNote extends StatelessWidget {
  const _SupportNote({super.key, required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
      child: Row(
        spacing: 10,
        children: [
          Icon(icon, size: 20, color: z.primary),
          Expanded(child: Text(text, style: ZV31Text.caption.copyWith(color: z.ink))),
        ],
      ),
    );
  }
}
