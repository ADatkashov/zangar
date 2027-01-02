import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../services.dart';
import '../state/chat_controller.dart';
import '../strings.dart';
import 'chat_header.dart';
import 'composer.dart';
import 'message_list.dart';
import 'notices.dart';
import 'soft_look.dart';
import 'soft_widgets.dart';

export 'chat_header.dart' show ChatHeader;

/// The chat of one order.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.services, required this.bookingId, this.header = const ChatHeader(), this.loadHeader});

  final ChatServices services;
  final String bookingId;

  /// What is already known when the screen opens.
  final ChatHeader header;

  /// Re-reads the order; null or a failure keeps what is shown.
  final Future<ChatHeader?> Function(BuildContext context)? loadHeader;

  static Route<void> route({
    required ChatServices services,
    required String bookingId,
    ChatHeader header = const ChatHeader(),
    Future<ChatHeader?> Function(BuildContext context)? loadHeader,
  }) => MaterialPageRoute<void>(
    settings: RouteSettings(name: ChatServices.routeName(bookingId)),
    builder: (_) => ChatScreen(services: services, bookingId: bookingId, header: header, loadHeader: loadHeader),
  );

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  late ChatHeader _header = widget.header;
  late final ChatController _ctl = ChatController(
    api: widget.services.api,
    cache: widget.services.cache,
    bookingId: widget.bookingId,
    name: widget.header.name,
    orderNumber: widget.header.orderNumber,
  );
  bool _resumed = true;
  bool _onTop = true;

  @override
  void initState() {
    super.initState();
    final state = WidgetsBinding.instance.lifecycleState;
    _resumed = state == null || state == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    widget.services.changes.addListener(_refresh);
    _ctl.addListener(_onState);
    unawaited(_ctl.open());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Covered by another route, or the app lock is over the app: not on the screen.
    _onTop = (ModalRoute.isCurrentOf(context) ?? true) && TickerMode.valuesOf(context).enabled;
    _visibility();
    unawaited(_loadHeader());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed == _resumed) return;
    _resumed = resumed;
    _visibility();
    if (resumed) unawaited(_refresh());
  }

  void _visibility() {
    final visible = _resumed && _onTop;
    _ctl.setVisible(visible);
    visible ? widget.services.presence.show(this, widget.bookingId) : widget.services.presence.hide(this);
  }

  Future<void> _refresh() => Future.wait([_ctl.refresh(), _loadHeader()]);

  Future<void> _loadHeader() async {
    final load = widget.loadHeader;
    if (load == null || !mounted) return;
    try {
      final header = await load(context);
      if (header == null || !mounted) return;
      _ctl
        ..name = header.name
        ..orderNumber = header.orderNumber;
      setState(() => _header = header);
    } on Object {
      // The header keeps what it had.
    }
  }

  void _onState() {
    final notice = _ctl.notice;
    if (notice != null) {
      _ctl.notice = null;
      final s = ChatStrings.of(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s[notice.name])));
    }
    setState(() {});
  }

  @override
  void dispose() {
    widget.services.presence.hide(this);
    widget.services.changes.removeListener(_refresh);
    WidgetsBinding.instance.removeObserver(this);
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ChatStrings.of(context);
    final z = ZangarColors.of(context);
    final side = widget.services.api.side;
    // The offline copy knows the name and number even when the order could not be read.
    final header = ChatHeader(
      name: _header.name.isEmpty ? _ctl.name : _header.name,
      orderNumber: _header.orderNumber.isEmpty ? _ctl.orderNumber : _header.orderNumber,
      status: _header.status,
    );
    final soft = ChatSoftLook.of(context);
    return RealtimeRefresh(
      topics: const {RealtimeTopics.chat, RealtimeTopics.order},
      bookingId: widget.bookingId,
      onRefresh: _refresh,
      child: Scaffold(
        key: const Key('order-chat'),
        backgroundColor: z.background,
        appBar: soft
            ? SoftHeaderBar(name: header.name.isEmpty ? s.peer(side) : header.name)
            : ChatHeaderBar(header: header, fallbackName: s.peer(side)) as PreferredSizeWidget,
        body: switch (_ctl.phase) {
          ChatPhase.loading => const Center(child: CircularProgressIndicator()),
          ChatPhase.failed => ZStateView(
            key: const Key('chat-failed'),
            icon: Icons.cloud_off_outlined,
            title: s['loadFailed'],
            actionLabel: s['retry'],
            onAction: _ctl.reload,
          ),
          ChatPhase.revoked => ZStateView(
            key: const Key('chat-revoked'),
            icon: Icons.lock_outline,
            title: s['revoked'],
            message: s['revokedHint'],
          ),
          ChatPhase.ready => _thread(context, s, soft ? header.orderNumber : ''),
        },
      ),
    );
  }

  /// [orderLine] is the number the soft look writes at the top of the thread, having no room for it in the header.
  Widget _thread(BuildContext context, ChatStrings s, String orderLine) {
    final closed = _ctl.closedReason;
    final lead = orderLine.isEmpty ? null : SoftOrderLine(number: orderLine);
    return Column(
      children: [
        if (_ctl.offline) const OfflineBar(),
        if (_ctl.messages.isEmpty) ?lead,
        Expanded(
          child: _ctl.messages.isEmpty
              ? ZStateView(
                  key: const Key('chat-empty'),
                  icon: Icons.chat_bubble_outline_rounded,
                  title: s['empty'],
                  message: _ctl.canPost ? s['emptyHint'] : null,
                )
              : SafeArea(top: false, bottom: false, child: MessageList(controller: _ctl, lead: lead)),
        ),
        if (_ctl.canPost)
          Composer(quickReplies: s.quickReplies(widget.services.api.side), onSend: _ctl.send)
        else if (closed != null)
          ChatSoftLook.of(context) ? SoftClosedFooter(text: s.closedShort(closed)) : ClosedFooter(text: s.closed(closed)),
      ],
    );
  }
}
