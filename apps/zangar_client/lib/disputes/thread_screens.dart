import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../booking/scope.dart';
import '../orders/orders_models.dart' show OrderDispute;
import '../orders/orders_widgets.dart';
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

/// Ref 44 "Обращение": the support card plus the correspondence. The opening message is the request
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

  IconData _categoryIcon(SupportCategory c) => switch (c) {
    SupportCategory.order => Icons.build_outlined,
    SupportCategory.payment => Icons.credit_card_outlined,
    SupportCategory.app => Icons.phone_android_outlined,
    SupportCategory.other => Icons.chat_bubble_outline_rounded,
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
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final shortId = request.id.length > 8
        ? request.id.substring(0, 8)
        : request.id;
    final z = ZangarColors.of(context);
    return ThreadView(
      ref: SupportThreadRef(request.id),
      titleKey: 'thSupportMessages',
      titleOverride: s['thAppealTitle'].replaceAll('{n}', shortId),
      groupedCard: true,
      footerBanner: request.answered
          ? Container(
              key: const Key('support-thread-closed'),
              padding: EdgeInsets.all(u(28)),
              decoration: BoxDecoration(
                color: z.success.bg,
                borderRadius: BorderRadius.circular(u(32)),
              ),
              child: Row(
                children: [
                  Container(
                    width: u(84),
                    height: u(84),
                    decoration: BoxDecoration(
                      color: c.card,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      size: u(46),
                      color: z.success.fg,
                    ),
                  ),
                  SizedBox(width: u(22)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s['supportAppealClosed'],
                          style: zHomeText(
                            size: u(30),
                            weight: FontWeight.w800,
                            color: c.ink,
                            height: 1.2,
                          ),
                        ),
                        SizedBox(height: u(4)),
                        Text(
                          '${s['thResolvedAt']} ${formatDayShort(s.lang, request.repliedAt ?? request.createdAt)} ${(request.repliedAt ?? request.createdAt).year}, ${formatTime(request.repliedAt ?? request.createdAt)}',
                          style: zHomeText(
                            size: u(27),
                            color: c.hint,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          : null,
      header: Padding(
        padding: EdgeInsets.fromLTRB(u(40), u(20), u(40), 0),
        child: Container(
          padding: EdgeInsets.all(u(22)),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(u(24)),
            border: Border.all(color: c.cardBorder.withValues(alpha: 0.55)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: u(96),
                height: u(96),
                decoration: BoxDecoration(
                  color: c.tile,
                  borderRadius: BorderRadius.circular(u(28)),
                ),
                child: Icon(
                  _categoryIcon(request.category),
                  size: u(50),
                  color: c.accent,
                ),
              ),
              SizedBox(width: u(24)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _categoryLabel(s, request.category),
                            key: const Key('support-thread-category'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: zHomeText(
                              size: u(32),
                              weight: FontWeight.w800,
                              color: c.ink,
                              height: 1.2,
                            ),
                          ),
                        ),
                        SizedBox(width: u(12)),
                        ZStatusBadge(
                          key: const Key('support-thread-status'),
                          kind: request.answered
                              ? ZStatusKind.success
                              : ZStatusKind.confirmed,
                          label: request.answered
                              ? s['supportAppealClosed']
                              : s['supportAppealOpen'],
                        ),
                      ],
                    ),
                    SizedBox(height: u(6)),
                    Text(
                      request.message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: zHomeText(size: u(28), color: c.hint, height: 1.3),
                    ),
                    SizedBox(height: u(6)),
                    Text(
                      dateTimeText(s, request.createdAt),
                      style: zHomeText(size: u(26), color: c.hint),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      opening: ThreadMessage.opening(
        id: 'opening-${request.id}',
        body: request.message,
        createdAt: request.createdAt,
      ),
    );
  }
}
