import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/models.dart' show DisputeReason;
import '../booking/scope.dart';
import '../checkout/checkout_common.dart' show networkImage;
import '../checkout/photo_io.dart' show PhotoSource;
import '../checkout/scope.dart';
import '../orders/order_photos.dart';
import '../orders/order_sheets.dart' show LavenderPill;
import '../orders/orders_models.dart' show OrderDispute;
import '../orders/orders_widgets.dart';
import '../shell/support_center.dart' show SupportCategory, SupportRequest;
import '../ui/feedback_section.dart' show reasonLabel;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDayShort, formatTime;
import 'scope.dart';
import 'thread_controller.dart';
import 'threads_api.dart';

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
        });
      }
    } on Object {
      // The brief from the order remains the source shown.
    }
  }

  @override
  Widget build(BuildContext context) {
    return _ThreadView(
      key: ValueKey('dispute-thread-$_status'),
      ref: DisputeThreadRef(widget.bookingId, widget.dispute.id),
      titleKey: 'thDisputeTitle',
      canPost: _status == 'open',
      showCancelDispute: _status == 'open',
      onCancelled: () => setState(() => _status = 'cancelled'),
      header: _DisputeHeader(
        serviceTitle: widget.serviceTitle,
        orderNumber: widget.orderNumber,
        imageUrl: widget.imageUrl,
        status: _status,
        reason: _reason ?? widget.dispute.reason,
        description: _description,
        resolution: _resolution,
      ),
    );
  }
}

class _DisputeHeader extends StatelessWidget {
  const _DisputeHeader({
    required this.serviceTitle,
    required this.orderNumber,
    this.imageUrl,
    required this.status,
    required this.reason,
    this.description,
    this.resolution,
  });
  final String serviceTitle;
  final String orderNumber;
  final String? imageUrl;
  final String status;
  final String reason;
  final String? description;
  final String? resolution;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (IconData icon, Color fg, Color bg) = switch (status) {
      'resolved' => (
        Icons.check_circle_rounded,
        dark ? const Color(0xFF6FE0A0) : const Color(0xFF0E7A45),
        dark ? const Color(0xFF12301F) : const Color(0xFFE2F6EA),
      ),
      'rejected' => (
        Icons.cancel_rounded,
        dark ? const Color(0xFFFF9C9C) : const Color(0xFFB3261E),
        dark ? const Color(0xFF3A1717) : const Color(0xFFFCE8E6),
      ),
      'cancelled' => (Icons.remove_circle_outline_rounded, c.hint, c.card),
      _ => (Icons.schedule_rounded, c.accent, c.accentSoft),
    };
    final statusLabel = switch (status) {
      'resolved' => s['fbDisputeResolved'],
      'rejected' => s['fbDisputeRejected'],
      'cancelled' => s['fbDisputeCancelled'],
      _ => s['fbDisputeOpen'],
    };
    final reasonText = _reasonLabelByWire(s, reason);
    return Padding(
      padding: EdgeInsets.fromLTRB(u(40), u(20), u(40), 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(u(28)),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(u(40)),
              border: Border.all(color: c.cardBorder),
            ),
            child: Row(
              children: [
                if (imageUrl != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(u(24)),
                    child: SizedBox(width: u(160), height: u(140), child: networkImage(imageUrl) ?? ColoredBox(color: c.tile)),
                  ),
                  SizedBox(width: u(24)),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        serviceTitle,
                        key: const Key('dispute-service'),
                        style: zHomeText(
                          size: u(34),
                          weight: FontWeight.w800,
                          color: c.ink,
                          height: 1.2,
                        ),
                      ),
                      SizedBox(height: u(6)),
                      Text(
                        s['orNumber'].replaceAll('{n}', orderNumber),
                        style: zHomeText(size: u(28), color: c.hint),
                      ),
                      if (reasonText != null)
                        Text(
                          s['thDisputeReason'].replaceAll('{r}', reasonText),
                          style: zHomeText(size: u(26), color: c.hint),
                        ),
                    ],
                  ),
                ),
                SizedBox(width: u(16)),
                Container(
                  key: const Key('dispute-status'),
                  padding: EdgeInsets.symmetric(
                    horizontal: u(20),
                    vertical: u(10),
                  ),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(u(28)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: u(32), color: fg),
                      SizedBox(width: u(8)),
                      Flexible(
                        child: Text(
                          statusLabel,
                          style: zHomeText(
                            size: u(24),
                            weight: FontWeight.w800,
                            color: fg,
                            height: 1.15,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: u(28)),
          _DisputeStepper(status: status),
          if (description != null && description!.isNotEmpty) ...[
            SizedBox(height: u(28)),
            Text(
              s['thDisputeDescription'],
              style: zHomeText(
                size: u(34),
                weight: FontWeight.w800,
                color: c.ink,
              ),
            ),
            SizedBox(height: u(12)),
            Container(
              key: const Key('dispute-description'),
              width: double.infinity,
              padding: EdgeInsets.all(u(28)),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(u(36)),
                border: Border.all(color: c.cardBorder),
              ),
              child: Text(
                description!,
                style: zHomeText(size: u(30), color: c.ink, height: 1.35),
              ),
            ),
          ],
          if (resolution != null && resolution!.isNotEmpty) ...[
            SizedBox(height: u(28)),
            Text(
              s['fbDecision'],
              style: zHomeText(
                size: u(34),
                weight: FontWeight.w800,
                color: c.ink,
              ),
            ),
            SizedBox(height: u(12)),
            Container(
              key: const Key('dispute-resolution'),
              width: double.infinity,
              padding: EdgeInsets.all(u(28)),
              decoration: BoxDecoration(
                color: c.accentSoft,
                borderRadius: BorderRadius.circular(u(36)),
              ),
              child: Text(
                resolution!,
                style: zHomeText(size: u(30), color: c.ink, height: 1.35),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The four dispute steps (ref 17). Only facts the server carries are marked done: the dispute
/// exists (opened), a decision exists when resolved/rejected, and closure when finished/cancelled.
class _DisputeStepper extends StatelessWidget {
  const _DisputeStepper({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final decided = status == 'resolved' || status == 'rejected';
    final done = [true, decided, decided, decided || status == 'cancelled'];
    final labels = [s['thStepOpen'], s['thStepReview'], s['thStepDecision'], s['thStepDone']];
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(40)),
      child: Column(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Positioned(left: u(70), right: u(70), child: Container(height: 2, color: c.cardBorder)),
              Row(
                children: [
                  for (var i = 0; i < 4; i++)
                    Expanded(
                      child: Center(
                        child: Container(
                          width: u(56),
                          height: u(56),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: done[i] ? c.accent : c.card,
                            border: Border.all(color: done[i] ? c.accent : c.cardBorder, width: 2),
                          ),
                          child: done[i] ? Icon(Icons.check_rounded, size: u(34), color: Colors.white) : null,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          SizedBox(height: u(10)),
          Row(
            children: [
              for (var i = 0; i < 4; i++)
                Expanded(
                  child: Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: zHomeText(size: u(23), weight: done[i] ? FontWeight.w800 : FontWeight.w500, color: done[i] ? c.ink : c.hint),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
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

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final shortId = request.id.length > 8 ? request.id.substring(0, 8) : request.id;
    final z = ZangarColors.of(context);
    return _ThreadView(
      ref: SupportThreadRef(request.id),
      titleKey: 'thSupportMessages',
      titleOverride: s['thAppealTitle'].replaceAll('{n}', shortId),
      groupedCard: true,
      footerBanner: request.answered
          ? Container(
              key: const Key('support-thread-closed'),
              padding: EdgeInsets.all(u(28)),
              decoration: BoxDecoration(color: z.success.bg, borderRadius: BorderRadius.circular(u(32))),
              child: Row(
                children: [
                  Container(
                    width: u(84),
                    height: u(84),
                    decoration: BoxDecoration(color: c.card, shape: BoxShape.circle),
                    child: Icon(Icons.check_rounded, size: u(46), color: z.success.fg),
                  ),
                  SizedBox(width: u(22)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s['supportAppealClosed'], style: zHomeText(size: u(30), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                        SizedBox(height: u(4)),
                        Text(
                          '${s['thResolvedAt']} ${formatDayShort(s.lang, request.repliedAt ?? request.createdAt)} ${(request.repliedAt ?? request.createdAt).year}, ${formatTime(request.repliedAt ?? request.createdAt)}',
                          style: zHomeText(size: u(27), color: c.hint, height: 1.3),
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
          padding: EdgeInsets.all(u(28)),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(u(36)),
            border: Border.all(color: c.cardBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: u(96),
                height: u(96),
                decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(28))),
                child: Icon(_categoryIcon(request.category), size: u(50), color: c.accent),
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
                          kind: request.answered ? ZStatusKind.success : ZStatusKind.pending,
                          label: request.answered ? s['supportAppealClosed'] : s['supportAppealOpen'],
                        ),
                      ],
                    ),
                    SizedBox(height: u(6)),
                    Text(request.message, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), color: c.hint, height: 1.3)),
                    SizedBox(height: u(6)),
                    Text(dateTimeText(s, request.createdAt), style: zHomeText(size: u(26), color: c.hint)),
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

/// The shared thread body: header, messages oldest first, and (while the server accepts messages) the composer.
class _ThreadView extends StatefulWidget {
  const _ThreadView({
    super.key,
    required this.ref,
    required this.titleKey,
    required this.header,
    this.opening,
    this.canPost = true,
    this.showCancelDispute = false,
    this.onCancelled,
    this.titleOverride,
    this.groupedCard = false,
    this.footerBanner,
  });
  final ThreadRef ref;
  final String titleKey;
  final Widget header;
  final ThreadMessage? opening;
  final bool canPost;
  final bool showCancelDispute;
  final VoidCallback? onCancelled;

  /// Centered header title replacing [titleKey] (ref 44 «Обращение #…»).
  final String? titleOverride;

  /// Wrap opening + messages in one card (ref 44 correspondence card).
  final bool groupedCard;

  /// Appended after the messages (ref 44 closed banner).
  final Widget? footerBanner;

  @override
  State<_ThreadView> createState() => _ThreadViewState();
}

class _ThreadViewState extends State<_ThreadView> {
  ThreadController? _ctl;
  final _text = TextEditingController();
  final _scroll = ScrollController();
  String? _error;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      final checkout = CheckoutScope.of(context);
      _ctl = ThreadController(
        ThreadsScope.of(context).api,
        widget.ref,
        picker: checkout.picker,
        uploader: checkout.uploader,
        canPost: widget.canPost,
      )..addListener(_onCtl);
      _ctl!.load();
    }
  }

  void _onCtl() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ctl?.removeListener(_onCtl);
    _ctl?.dispose();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _scrollDown() async {
    await Future<void>.delayed(Duration.zero);
    if (mounted && _scroll.hasClients) {
      unawaited(
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        ),
      );
    }
  }

  Future<void> _send() async {
    final s = Strings.of(context);
    final ctl = _ctl!;
    final result = await ctl.send(_text.text);
    if (!mounted) return;
    switch (result) {
      case null:
        _text.clear();
        setState(() => _error = null);
        await _scrollDown();
      case ThreadSend.empty:
        setState(() => _error = s['thEmptyBody']);
      case ThreadSend.photosBusy:
        setState(() => _error = s['thPhotosBusy']);
      case ThreadSend.photosFailed:
        setState(() => _error = s['thPhotosFailed']);
      case ThreadSend.invalidPhotos:
        setState(() => _error = s['thInvalidPhotos']);
      case ThreadSend.frozen:
        setState(() => _error = s['thSendFrozen']);
      case ThreadSend.busy:
        break;
      case ThreadSend.failed:
        setState(() => _error = s['thSendFailed']);
    }
  }

  Future<void> _cancelDispute() async {
    final s = Strings.of(context);
    final ctl = _ctl!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s['thCancelDisputeTitle']),
        content: Text(s['thCancelDisputeBody']),
        actions: [
          TextButton(
            key: const Key('thread-cancel-keep'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(s['cancel']),
          ),
          FilledButton(
            key: const Key('thread-cancel-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(s['thCancelDisputeConfirm']),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final result = await ctl.cancelDispute();
    if (!mounted) return;
    if (result == null) {
      _snack(s['thCancelled']);
      widget.onCancelled?.call();
    } else if (result == ThreadSend.frozen) {
      _snack(s['thSendFrozen']);
      widget.onCancelled?.call();
    } else {
      _snack(s['thSendFailed']);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final ctl = _ctl!;
    return Scaffold(
      key: const Key('thread-screen'),
      body: LayoutBuilder(
        builder: (context, box) {
          return ZHomeScale(
            unit: ZHomeScale.unitFor(box.maxWidth),
            child: Builder(
              builder: (context) {
                final u = context.hpx;
                final c = ZHomeColors.of(context);
                return SafeArea(
                  bottom: false,
                  child: Column(
                    children: [
                      if (widget.titleOverride != null)
                        Padding(
                          padding: EdgeInsets.fromLTRB(u(14), u(14), u(14), u(8)),
                          child: Row(
                            children: [
                              Semantics(
                                button: true,
                                label: s['detailsBack'],
                                child: InkWell(
                                  key: const Key('checkout-back'),
                                  customBorder: const CircleBorder(),
                                  onTap: () => Navigator.of(context).maybePop(),
                                  child: SizedBox(width: u(96), height: u(96), child: Icon(Icons.arrow_back_rounded, size: u(54), color: c.accent)),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  widget.titleOverride!,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: zHomeText(size: u(38), weight: FontWeight.w800, color: c.ink, height: 1.15),
                                ),
                              ),
                              SizedBox(width: u(96)),
                            ],
                          ),
                        )
                      else
                        ZCheckoutHeader(
                          title: s[widget.titleKey],
                          backLabel: s['detailsBack'],
                          onBack: () => Navigator.of(context).maybePop(),
                        ),
                      Expanded(
                        child:
                            ctl.loading &&
                                ctl.messages.isEmpty &&
                                !ctl.failed &&
                                !ctl.notFound
                            ? Center(
                                key: const Key('thread-loading'),
                                child: Semantics(
                                  label: s['rvSending'],
                                  child: const CircularProgressIndicator(),
                                ),
                              )
                            : ctl.notFound
                            ? _ThreadPlaceholder(
                                icon: Icons.search_off_rounded,
                                text: s['thNotFound'],
                                textKey: const Key('thread-notfound'),
                              )
                            : ctl.failed && ctl.messages.isEmpty
                            ? _ThreadPlaceholder(
                                icon: Icons.cloud_off_rounded,
                                text: s['thLoadFailed'],
                                textKey: const Key('thread-error'),
                                onRetry: () => ctl.load(),
                              )
                            : RefreshIndicator(
                                onRefresh: () => ctl.load(silent: true),
                                child: ListView(
                                  controller: _scroll,
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: EdgeInsets.only(bottom: u(30)),
                                  children: [
                                    widget.header,
                                    OrderSectionTitle(
                                      s[widget.titleKey == 'thDisputeTitle'
                                          ? 'thMessages'
                                          : 'thSupportMessages'],
                                    ),
                                    if (widget.opening == null &&
                                        ctl.messages.isEmpty)
                                      Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: u(45),
                                        ),
                                        child: Text(
                                          s['thNoMessages'],
                                          key: const Key('thread-empty'),
                                          style: zHomeText(
                                            size: u(28),
                                            color: c.hint,
                                          ),
                                        ),
                                      ),
                                    // Attachments at creation (API 1.41.0): the server stores the opening
                                    // message (same body, with photos) as the first thread row; the synthesized
                                    // opening would duplicate it, so it yields to that first row.
                                    if (widget.groupedCard)
                                      Padding(
                                        padding: EdgeInsets.fromLTRB(u(40), u(20), u(40), 0),
                                        child: Container(
                                          padding: EdgeInsets.all(u(24)),
                                          decoration: BoxDecoration(
                                            color: c.card,
                                            borderRadius: BorderRadius.circular(u(36)),
                                            border: Border.all(color: c.cardBorder),
                                          ),
                                          child: Column(
                                            children: [
                                              if (widget.opening != null &&
                                                  (ctl.messages.isEmpty || ctl.messages.first.body != widget.opening!.body))
                                                _MessageBubble(message: widget.opening!, ctl: ctl, inset: false, grouped: true),
                                              for (final m in ctl.messages)
                                                _MessageBubble(key: Key('thread-message-${m.id}'), message: m, ctl: ctl, inset: false, grouped: true),
                                              if (widget.footerBanner != null) ...[
                                                SizedBox(height: u(20)),
                                                widget.footerBanner!,
                                              ],
                                            ],
                                          ),
                                        ),
                                      )
                                    else ...[
                                      if (widget.opening != null &&
                                          (ctl.messages.isEmpty || ctl.messages.first.body != widget.opening!.body))
                                        _MessageBubble(
                                          message: widget.opening!,
                                          ctl: ctl,
                                        ),
                                      for (final m in ctl.messages)
                                        _MessageBubble(
                                          key: Key('thread-message-${m.id}'),
                                          message: m,
                                          ctl: ctl,
                                        ),
                                      if (widget.footerBanner != null)
                                        Padding(padding: EdgeInsets.fromLTRB(u(45), u(20), u(45), 0), child: widget.footerBanner!),
                                    ],
                                  ],
                                ),
                              ),
                      ),
                      if (ctl.canPost)
                        _composer(context, ctl)
                      else
                        _frozenBanner(context),
                      if (widget.showCancelDispute && ctl.canPost)
                        Padding(
                          padding: EdgeInsets.fromLTRB(u(45), 0, u(45), u(24)),
                          child: LavenderPill(
                            key: const Key('thread-cancel-dispute'),
                            label: s['thCancelDispute'],
                            onPressed: ctl.cancelling ? () {} : _cancelDispute,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _frozenBanner(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Container(
      key: const Key('thread-frozen'),
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(u(45), u(24), u(45), u(24)),
      decoration: BoxDecoration(
        color: c.navBar,
        border: Border(top: BorderSide(color: c.cardBorder)),
      ),
      child: SafeArea(
        top: false,
        child: Text(
          s['thSendFrozen'],
          textAlign: TextAlign.center,
          style: zHomeText(size: u(28), color: c.hint, height: 1.3),
        ),
      ),
    );
  }

  Widget _composer(BuildContext context, ThreadController ctl) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final error = _error ?? (ctl.notice == null ? null : s[ctl.notice!]);
    return Container(
      padding: EdgeInsets.fromLTRB(u(45), u(16), u(45), u(16)),
      decoration: BoxDecoration(
        color: c.navBar,
        border: Border(top: BorderSide(color: c.cardBorder)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (ctl.photos.isNotEmpty) ...[
                Wrap(
                  spacing: u(14),
                  runSpacing: u(14),
                  children: [
                    for (final p in ctl.photos) _DraftThumb(photo: p, ctl: ctl),
                  ],
                ),
                SizedBox(height: u(16)),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    key: const Key('thread-photo-camera'),
                    tooltip: s['thPhotoFromCamera'],
                    onPressed: ctl.sending
                        ? null
                        : () => ctl.addPhoto(PhotoSource.camera),
                    icon: Icon(
                      Icons.photo_camera_outlined,
                      color: c.accent,
                      size: u(52),
                    ),
                  ),
                  IconButton(
                    key: const Key('thread-photo-gallery'),
                    tooltip: s['thPhotoFromGallery'],
                    onPressed: ctl.sending
                        ? null
                        : () => ctl.addPhoto(PhotoSource.gallery),
                    icon: Icon(
                      Icons.photo_library_outlined,
                      color: c.accent,
                      size: u(52),
                    ),
                  ),
                  SizedBox(width: u(8)),
                  Expanded(
                    child: TextField(
                      key: const Key('thread-input'),
                      controller: _text,
                      maxLength: maxThreadBody,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      style: zHomeText(size: u(30), color: c.ink),
                      decoration: InputDecoration(
                        hintText: s['thWriteHint'],
                        hintStyle: zHomeText(size: u(30), color: c.hint),
                        errorText: error,
                        filled: true,
                        fillColor: c.field,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(u(28)),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                      },
                    ),
                  ),
                ],
              ),
              SizedBox(height: u(14)),
              GradientPill(
                key: const Key('thread-send'),
                label: s['thSend'],
                icon: Icons.send_rounded,
                compact: true,
                busy: ctl.sending,
                onPressed: ctl.sending ? null : _send,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThreadPlaceholder extends StatelessWidget {
  const _ThreadPlaceholder({
    required this.icon,
    required this.text,
    required this.textKey,
    this.onRetry,
  });
  final IconData icon;
  final String text;
  final Key textKey;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Center(
      child: Padding(
        padding: EdgeInsets.all(u(60)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: c.hint, size: u(120)),
            SizedBox(height: u(20)),
            Text(
              text,
              key: textKey,
              textAlign: TextAlign.center,
              style: zHomeText(
                size: u(38),
                weight: FontWeight.w800,
                color: c.ink,
              ),
            ),
            if (onRetry != null) ...[
              SizedBox(height: u(24)),
              GradientPill(
                key: const Key('thread-retry'),
                label: s['retry'],
                compact: true,
                onPressed: onRetry,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One draft photo in the composer: the local preview while uploading, an honest retry when the upload
/// failed, and always a remove affordance (the reservation itself expires server-side when unused).
class _DraftThumb extends StatelessWidget {
  const _DraftThumb({required this.photo, required this.ctl});
  final ThreadDraftPhoto photo;
  final ThreadController ctl;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return SizedBox(
      width: u(140),
      height: u(140),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(u(24)),
            child: SizedBox(
              width: u(140),
              height: u(140),
              child: ColoredBox(
                color: c.tile,
                child: Image.memory(
                  photo.bytes,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      Icon(Icons.image_outlined, color: c.hint, size: u(48)),
                ),
              ),
            ),
          ),
          if (photo.state == ThreadPhotoState.uploading)
            ColoredBox(
              color: Colors.black38,
              child: Center(
                child: Text(
                  '${(photo.progress * 100).toInt()}%',
                  key: Key('thread-photo-progress-${photo.localId}'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          if (photo.state == ThreadPhotoState.failed)
            Semantics(
              button: true,
              label: '${s['thPhotoFailed']} ${s['orHPhotoRetry']}',
              excludeSemantics: true,
              child: GestureDetector(
                key: Key('thread-photo-retry-${photo.localId}'),
                onTap: () => ctl.retryPhoto(photo),
                child: ColoredBox(
                  color: Colors.black38,
                  child: Center(
                    child: Icon(
                      Icons.refresh_rounded,
                      color: Colors.white,
                      size: u(56),
                    ),
                  ),
                ),
              ),
            ),
          PositionedDirectional(
            top: 0,
            end: 0,
            child: Semantics(
              button: true,
              label: s['orCancelKeep'],
              excludeSemantics: true,
              child: GestureDetector(
                key: Key('thread-photo-remove-${photo.localId}'),
                onTap: () => ctl.removePhoto(photo),
                child: Container(
                  width: u(56),
                  height: u(56),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black54,
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    color: Colors.white,
                    size: u(36),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({super.key, required this.message, required this.ctl, this.inset = true, this.grouped = false});
  final ThreadMessage message;
  final ThreadController ctl;

  /// Horizontal page inset (false inside the grouped correspondence card, ref 44).
  final bool inset;

  /// Inside the grouped card: other participants' bubbles take the field fill.
  final bool grouped;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final author = message.mine
        ? s['thYou']
        : message.authorRole == 'pro'
        ? s['thMaster']
        : s['thSupport'];
    final otherIcon = message.authorRole == 'pro' ? Icons.person_rounded : Icons.support_agent_rounded;
    final viewer = [
      for (final p in message.photos)
        ViewerPhoto(id: p.id, caption: author, load: () => ctl.photoUrl(p.id)),
    ];
    final bubble = Container(
      padding: EdgeInsets.all(u(24)),
      decoration: BoxDecoration(
        color: message.mine ? c.accentSoft : (grouped ? c.field : c.card),
        borderRadius: BorderRadius.circular(u(32)),
        border: message.mine || grouped ? null : Border.all(color: c.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message.body,
            style: zHomeText(size: u(30), color: c.ink, height: 1.35),
          ),
          if (message.photos.isNotEmpty) ...[
            SizedBox(height: u(16)),
            Wrap(
              spacing: u(12),
              runSpacing: u(12),
              children: [
                for (var i = 0; i < message.photos.length; i++)
                  SizedBox(
                    width: u(150),
                    height: u(150),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(u(24)),
                      child: RemotePhoto(
                        key: ValueKey('thread-photo-${message.photos[i].id}'),
                        cacheKey:
                            'thread-${message.id}-${message.photos[i].id}',
                        load: () => ctl.photoUrl(message.photos[i].id),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            fullscreenDialog: true,
                            builder: (_) =>
                                PhotoViewer(photos: viewer, start: i),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
    return Semantics(
      container: true,
      label:
          '$author, ${dateTimeText(s, message.createdAt)}${message.body.isEmpty ? '' : ': ${message.body}'}',
      excludeSemantics: true,
      child: Padding(
        padding: inset ? EdgeInsets.fromLTRB(u(45), u(18), u(45), 0) : EdgeInsets.only(top: u(18)),
        child: Align(
          alignment: message.mine
              ? Alignment.centerRight
              : Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: u(640)),
            child: Column(
              crossAxisAlignment: message.mine
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!message.mine) ...[
                      Container(
                        width: u(76),
                        height: u(76),
                        decoration: BoxDecoration(color: c.tile, shape: BoxShape.circle),
                        child: Icon(otherIcon, color: c.accent, size: u(42)),
                      ),
                      SizedBox(width: u(16)),
                    ],
                    Flexible(
                      child: Text(
                        author,
                        style: zHomeText(
                          size: u(26),
                          weight: FontWeight.w800,
                          color: c.ink,
                        ),
                      ),
                    ),
                    SizedBox(width: u(12)),
                    Text(
                      dateTimeText(s, message.createdAt),
                      style: zHomeText(size: u(24), color: c.hint),
                    ),
                  ],
                ),
                SizedBox(height: u(8)),
                bubble,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The dispute reason as the existing copy (`reasonLabel` works on the typed enum); the brief carries
/// the wire name (`no_show`), the typed model the enum name (`noShow`) — both are accepted.
String? _reasonLabelByWire(Strings s, String wire) {
  final r = switch (wire) {
    'price' => DisputeReason.price,
    'quality' => DisputeReason.quality,
    'noShow' || 'no_show' => DisputeReason.noShow,
    'damage' => DisputeReason.damage,
    'other' => DisputeReason.other,
    _ => null,
  };
  return r == null ? null : reasonLabel(s, r);
}
