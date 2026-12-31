import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../checkout/scope.dart';
import '../orders/orders_widgets.dart';
import '../ui/strings.dart';
import '../ui/unsaved_guard.dart';
import 'scope.dart';
import 'thread_controller.dart';
import 'threads_api.dart';
import 'thread_message_bubble.dart';
import 'thread_placeholder.dart';
import 'thread_composer.dart';
import 'dispute_transcript.dart' show ThreadAddMessageButton;

/// The shared thread body: header, messages oldest first, and (while the server accepts messages) the composer.
class ThreadView extends StatefulWidget {
  const ThreadView({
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
    this.bodyBuilder,
    this.addMessageAction = false,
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

  /// Ref 26: replaces the section title + message list (transcript cards).
  final Widget Function(BuildContext, ThreadController)? bodyBuilder;

  /// Ref 26: the composer opens behind a primary «Добавить сообщение» button.
  final bool addMessageAction;

  @override
  State<ThreadView> createState() => _ThreadViewState();
}

class _ThreadViewState extends State<ThreadView> {
  ThreadController? _ctl;
  final _text = TextEditingController();
  final _scroll = ScrollController();
  String? _error;
  bool _started = false, _composing = false;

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

  @override
  void didUpdateWidget(ThreadView old) {
    super.didUpdateWidget(old);
    // Decided elsewhere: the composer gives way to the frozen banner; the typed text stays in its controller.
    if (old.canPost && !widget.canPost) {
      _ctl?.freeze();
      unawaited(_ctl?.load(silent: true));
    }
  }

  String? get _bookingId {
    final ref = widget.ref;
    return ref is DisputeThreadRef ? ref.bookingId : null;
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
    return _keepingDraft(ctl, RealtimeRefresh(topics: const {RealtimeTopics.chat}, bookingId: _bookingId, onRefresh: () => ctl.load(silent: true), child: Scaffold(
      key: const Key('thread-screen'), backgroundColor: ZV31.of(context).bg,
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
                          padding: EdgeInsets.fromLTRB(
                            u(14),
                            u(14),
                            u(14),
                            u(8),
                          ),
                          child: Row(
                            children: [
                              Semantics(
                                button: true,
                                label: s['detailsBack'],
                                child: InkWell(
                                  key: const Key('checkout-back'),
                                  customBorder: const CircleBorder(),
                                  onTap: () => Navigator.of(context).maybePop(),
                                  child: SizedBox(
                                    width: u(96) < 48 ? 48 : u(96),
                                    height: u(96) < 48 ? 48 : u(96),
                                    child: Icon(
                                      Icons.arrow_back_rounded,
                                      size: u(54),
                                      color: c.accent,
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  widget.titleOverride!,
                                  key: const Key('support-title'),
                                  textAlign: TextAlign.center,
                                  style: zHomeText(
                                    size: u(38),
                                    weight: FontWeight.w800,
                                    color: c.ink,
                                    height: 1.15,
                                  ),
                                ),
                              ),
                              SizedBox(width: u(96) < 48 ? 48 : u(96)),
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
                            ? ThreadPlaceholder(
                                icon: Icons.search_off_rounded,
                                text: s['thNotFound'],
                                textKey: const Key('thread-notfound'),
                              )
                            : ctl.failed && ctl.messages.isEmpty
                            ? ThreadPlaceholder(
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
                                    if (widget.bodyBuilder != null) widget.bodyBuilder!(context, ctl) else ...[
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
                                        padding: EdgeInsets.fromLTRB(
                                          u(40),
                                          u(20),
                                          u(40),
                                          0,
                                        ),
                                        child: Container(
                                          padding: EdgeInsets.all(u(24)),
                                          decoration: BoxDecoration(
                                            color: c.card,
                                            borderRadius: BorderRadius.circular(
                                              u(36),
                                            ),
                                            border: Border.all(
                                              color: c.cardBorder,
                                            ),
                                          ),
                                          child: Column(
                                            children: [
                                              if (widget.opening != null &&
                                                  (ctl.messages.isEmpty ||
                                                      ctl.messages.first.body !=
                                                          widget.opening!.body))
                                                ThreadMessageBubble(
                                                  message: widget.opening!,
                                                  ctl: ctl,
                                                  inset: false,
                                                  grouped: true,
                                                ),
                                              for (final m in ctl.messages)
                                                ThreadMessageBubble(
                                                  key: Key(
                                                    'thread-message-${m.id}',
                                                  ),
                                                  message: m,
                                                  ctl: ctl,
                                                  inset: false,
                                                  grouped: true,
                                                ),
                                              if (widget.footerBanner !=
                                                  null) ...[
                                                SizedBox(height: u(20)),
                                                widget.footerBanner!,
                                              ],
                                            ],
                                          ),
                                        ),
                                      )
                                    else ...[
                                      if (widget.opening != null &&
                                          (ctl.messages.isEmpty ||
                                              ctl.messages.first.body !=
                                                  widget.opening!.body))
                                        ThreadMessageBubble(
                                          message: widget.opening!,
                                          ctl: ctl,
                                        ),
                                      for (final m in ctl.messages)
                                        ThreadMessageBubble(
                                          key: Key('thread-message-${m.id}'),
                                          message: m,
                                          ctl: ctl,
                                        ),
                                      if (widget.footerBanner != null)
                                        Padding(
                                          padding: EdgeInsets.fromLTRB(
                                            u(45),
                                            u(20),
                                            u(45),
                                            0,
                                          ),
                                          child: widget.footerBanner!,
                                        ),
                                    ],
                                    ],
                                  ],
                                ),
                              ),
                      ),
                      _bottomBar(context, ctl),
                      if (widget.showCancelDispute && ctl.canPost)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                          child: SizedBox(
                            width: double.infinity,
                            child: TextButton(
                              key: const Key('thread-cancel-dispute'),
                              onPressed: ctl.cancelling ? null : _cancelDispute,
                              child: Text(s['thCancelDispute'], textAlign: TextAlign.center),
                            ),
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
    )));
  }

  /// A typed reply or attached photos are not thrown away by Back without asking.
  Widget _keepingDraft(ThreadController ctl, Widget child) =>
      UnsavedChangesGuard(listenable: Listenable.merge([_text, ctl]), dirty: () => ctl.canPost && (_text.text.trim().isNotEmpty || ctl.photos.isNotEmpty), child: child);

  /// Composer while the server accepts messages (behind «Добавить сообщение» on ref 26), otherwise the frozen banner.
  Widget _bottomBar(BuildContext context, ThreadController ctl) {
    if (!ctl.canPost) return _frozenBanner(context);
    if (widget.addMessageAction && !_composing) return ThreadAddMessageButton(onPressed: () => setState(() => _composing = true));
    return ThreadComposer(
      controller: ctl,
      text: _text,
      validationError: _error,
      onChanged: () {
        if (_error != null) setState(() => _error = null);
      },
      onSend: _send,
    );
  }

  Widget _frozenBanner(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return SafeArea(
      key: const Key('thread-frozen'),
      top: false,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
        child: Row(children: [
          Icon(Icons.lock_outline_rounded, size: 18, color: z.inkMuted),
          const SizedBox(width: 10),
          Expanded(child: Text(s['thSendFrozen'], style: ZV31Text.caption.copyWith(color: z.ink))),
        ]),
      ),
    );
  }
}
