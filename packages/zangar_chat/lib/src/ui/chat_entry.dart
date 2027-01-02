import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../api/chat_api.dart';
import '../services.dart';
import '../state/chat_receipts.dart';
import '../strings.dart';
import 'chat_screen.dart';
import 'initials_avatar.dart';
import 'soft_look.dart';
import 'soft_widgets.dart';
import 'unread_badge.dart';

/// The order screen's way into the chat, with the unread counter. Shown while the chat is open and afterwards only if
/// there is something to read; hidden without [ChatScope].
class ChatEntry extends StatefulWidget {
  const ChatEntry({
    super.key,
    required this.bookingId,
    this.header = const ChatHeader(),
    this.loadHeader,
    this.padding = EdgeInsets.zero,
    this.subtitle,
    this.fallback,
  });

  final String bookingId;
  final ChatHeader header;
  final Future<ChatHeader?> Function(BuildContext context)? loadHeader;

  /// Applied only when the entry is shown.
  final EdgeInsets padding;

  /// Under the name, in the soft look only.
  final String? subtitle;

  /// Drawn instead of the entry while it is hidden, e.g. the plain row of the person it would have named.
  final Widget? fallback;

  @override
  State<ChatEntry> createState() => _ChatEntryState();
}

class _ChatEntryState extends State<ChatEntry> with WidgetsBindingObserver, AutomaticKeepAliveClientMixin {
  ChatServices? _services;
  ChatReceipts? _receipts;
  bool _shown = false;
  bool _open = false;
  int _unread = 0;
  int _request = 0;

  /// Scrolled out of a list, it keeps what it read.
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = ChatScope.maybeOf(context);
    if (services == _services) return;
    _services?.changes.removeListener(_load);
    _services = services;
    _receipts = services == null ? null : ChatReceipts(services.api, widget.bookingId);
    services?.changes.addListener(_load);
    unawaited(_load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_load());
  }

  Future<void> _load() async {
    final services = _services;
    if (services == null) return;
    final request = ++_request;
    bool current() => mounted && request == _request;
    try {
      final page = await services.api.page(widget.bookingId);
      if (!current()) return;
      setState(() {
        _open = page.canPost;
        _unread = page.unread;
        _shown = page.canPost || page.messages.isNotEmpty;
      });
      // Fetched, so delivered; reading happens in the chat.
      _receipts!.known(page.myReadSeq);
      final last = page.messages.where((m) => m.author == services.api.side.peer).lastOrNull?.seq;
      if (last != null) await _receipts!.report(last, visible: false);
    } on ChatException catch (e) {
      if (!current()) return;
      if (e.revoked) {
        unawaited(services.cache.remove(widget.bookingId));
        setState(() => _shown = false);
        return;
      }
      final cached = await services.cache.read(widget.bookingId);
      if (current() && cached != null) {
        setState(() {
          _open = cached.page.canPost;
          _shown = cached.page.canPost || cached.page.messages.isNotEmpty;
        });
      }
    } on Object {
      // An unreadable answer changes nothing on screen.
    }
  }

  Future<void> _openChat() async {
    final services = _services!;
    await Navigator.of(context).push(
      ChatScreen.route(services: services, bookingId: widget.bookingId, header: widget.header, loadHeader: widget.loadHeader),
    );
    if (mounted) unawaited(_load());
  }

  @override
  void dispose() {
    _services?.changes.removeListener(_load);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final services = _services;
    final hidden = widget.fallback ?? const SizedBox.shrink();
    if (services == null) return hidden;
    return RealtimeRefresh(
      topics: const {RealtimeTopics.chat, RealtimeTopics.order},
      bookingId: widget.bookingId,
      onRefresh: _load,
      child: _shown ? Padding(padding: widget.padding, child: _card(context, services.api.side)) : hidden,
    );
  }

  Widget _card(BuildContext context, ChatSide side) {
    final s = ChatStrings.of(context);
    if (ChatSoftLook.of(context)) {
      return SoftChatEntryRow(
        header: widget.header,
        fallbackName: s.peer(side),
        subtitle: widget.subtitle,
        unread: _unread,
        onTap: _openChat,
      );
    }
    final z = ZangarColors.of(context);
    final text = Theme.of(context).textTheme;
    final name = widget.header.name.isEmpty ? s.peer(side) : widget.header.name;
    final radius = BorderRadius.circular(18);
    return Material(
      color: z.card,
      shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: z.outline)),
      child: InkWell(
        key: const Key('chat-entry'),
        borderRadius: radius,
        onTap: _openChat,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: MergeSemantics(
            child: Row(
              children: [
                InitialsAvatar(name: widget.header.name, size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: text.titleMedium?.copyWith(fontSize: 16)),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(Icons.chat_bubble_outline_rounded, size: 16, color: z.primary),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              _open ? s.write(side) : s['history'],
                              style: text.bodyMedium?.copyWith(color: z.primary, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (_unread > 0) ...[const SizedBox(width: 8), UnreadBadge(count: _unread)],
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, color: z.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
