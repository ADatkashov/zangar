import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../checkout/scope.dart';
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
    this.bottomNote,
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

  /// Header title replacing [titleKey] («Обращение #…»).
  final String? titleOverride;

  /// Stands above the composer while a message can be sent (127:104559).
  final Widget? bottomNote;

  /// Appended after the messages (the closed banner of a support request).
  final Widget? footerBanner;

  /// Replaces the message list (the dispute transcript).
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
                return SafeArea(
                  bottom: false,
                  child: Column(
                    children: [
                      _ThreadHeader(title: widget.titleOverride ?? s[widget.titleKey], backLabel: s['detailsBack']),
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
                                    if (widget.bodyBuilder != null) widget.bodyBuilder!(context, ctl) else ..._messages(context, ctl),
                                  ],
                                ),
                              ),
                      ),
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
                      if (widget.bottomNote != null && ctl.canPost && !_largeText) widget.bottomNote!,
                      _bottomBar(context, ctl),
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

  /// At large text the note would leave no room for the messages: it scrolls with them instead of being pinned.
  bool get _largeText => MediaQuery.textScalerOf(context).scale(10) > 13;

  /// The request itself, then the answers, oldest first.
  List<Widget> _messages(BuildContext context, ThreadController ctl) {
    final s = Strings.of(context);
    final opening = widget.opening;
    return [
      if (opening == null && ctl.messages.isEmpty)
        Padding(
          padding: const EdgeInsets.all(20),
          child: Text(s['thNoMessages'], key: const Key('thread-empty'), style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted)),
        ),
      // Attachments at creation (API 1.41.0): the server stores the opening message (same body, with photos)
      // as the first thread row; the synthesized opening would duplicate it, so it yields to that row.
      if (opening != null && (ctl.messages.isEmpty || ctl.messages.first.body != opening.body))
        ThreadMessageBubble(message: opening, ctl: ctl),
      for (final m in ctl.messages) ThreadMessageBubble(key: Key('thread-message-${m.id}'), message: m, ctl: ctl),
      if (widget.bottomNote != null && ctl.canPost && _largeText) Padding(padding: const EdgeInsets.only(top: 12), child: widget.bottomNote!),
      if (widget.footerBanner != null) Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: widget.footerBanner!),
    ];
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

/// `V3/AppBar` with a back arrow and a centred title. Drawn here, not with `ZV31AppBar`: captures and tests address
/// the back button and the title by key.
class _ThreadHeader extends StatelessWidget {
  const _ThreadHeader({required this.title, required this.backLabel});
  final String title;
  final String backLabel;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    // The title has the room between the two 48 dp sides: past this scale a long word would break.
    return MediaQuery.withClampedTextScaling(maxScaleFactor: 1.4, child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            IconButton(
              key: const Key('checkout-back'),
              tooltip: backLabel,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: () => Navigator.of(context).maybePop(),
              icon: ZV31Icon(ZV31Glyph.arrowLeft, size: 24, color: z.ink),
            ),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title, key: const Key('support-title'), textAlign: TextAlign.center, style: ZV31Text.section.copyWith(color: z.ink)),
              ),
            ),
            const SizedBox(width: 48),
          ],
        ),
      ),
    ));
  }
}
