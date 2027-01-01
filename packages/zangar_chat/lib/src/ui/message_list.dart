import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../models/message.dart';
import '../state/chat_controller.dart';
import '../strings.dart';
import 'message_bubble.dart';
import 'notices.dart';
import 'soft_look.dart';
import 'soft_widgets.dart';
import 'top_aligned.dart';

/// The thread, newest at the bottom. Older pages load when the top is reached; new messages scroll into view only
/// for someone who is already at the bottom.
class MessageList extends StatefulWidget {
  const MessageList({super.key, required this.controller, this.lead});

  final ChatController controller;

  /// Scrolls with the thread, above its first message.
  final Widget? lead;

  @override
  State<MessageList> createState() => _MessageListState();
}

class _MessageListState extends State<MessageList> {
  static const _edge = 60.0;
  final _scroll = ScrollController();
  final _center = GlobalKey();

  /// Messages up to this sequence number lay out upwards from the centre, later ones downwards from it, so neither
  /// an older page nor a new message moves what is being read.
  late final int _anchor = widget.controller.messages.where((m) => m.stored).lastOrNull?.seq ?? 0;
  String? _newest;
  bool _atBottom = true;
  int _missed = 0;

  @override
  void initState() {
    super.initState();
    _newest = widget.controller.messages.lastOrNull?.key;
    widget.controller.addListener(_onChange);
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onFrame(toBottom: true));
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChange);
    _scroll.dispose();
    super.dispose();
  }

  void _onChange() {
    final messages = widget.controller.messages;
    final newest = messages.lastOrNull;
    final changed = newest != null && newest.key != _newest;
    final previous = _newest;
    _newest = newest?.key;
    final follow = _atBottom || (changed && widget.controller.isOwn(newest) && !newest.stored);
    if (changed && !follow) {
      final from = messages.indexWhere((m) => m.key == previous);
      _missed += messages.skip(from + 1).where((m) => !widget.controller.isOwn(m)).length;
    }
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => _onFrame(toBottom: follow));
  }

  void _onFrame({required bool toBottom}) {
    if (!mounted || !_scroll.hasClients) return;
    final position = _scroll.position;
    if (toBottom && position.pixels != position.minScrollExtent) _scroll.jumpTo(position.minScrollExtent);
    _onScroll();
  }

  void _onScroll() {
    final position = _scroll.position;
    final bottom = position.pixels <= position.minScrollExtent + _edge;
    if (bottom != _atBottom || (bottom && _missed > 0)) {
      setState(() {
        _atBottom = bottom;
        if (bottom) _missed = 0;
      });
    }
    if (position.pixels >= position.maxScrollExtent - 200 && !widget.controller.olderFailed) {
      widget.controller.loadOlder();
    }
  }

  Widget _row(List<ChatMessage> all, int i, DateTime today) {
    final ctl = widget.controller;
    final m = all[i];
    final at = m.createdAt;
    final newDay = i == 0 || !DateUtils.isSameDay(all[i - 1].createdAt, at);
    final own = ctl.isOwn(m);
    final status = own ? ctl.statusOf(m) : null;
    final onRetry = own && m.failed && ctl.canPost ? () => ctl.retry(m.key) : null;
    final bubble = ChatSoftLook.of(context)
        ? SoftMessageBubble(key: ValueKey(m.key), message: m, status: status, onRetry: onRetry)
        : MessageBubble(key: ValueKey(m.key), message: m, status: status, onRetry: onRetry);
    return newDay ? Column(children: [DaySeparator(day: at, today: today), bubble]) : bubble;
  }

  Widget? _top() {
    final ctl = widget.controller;
    if (ctl.loadingOlder) {
      return const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator(key: Key('chat-older'))));
    }
    if (!ctl.olderFailed) return null;
    final s = ChatStrings.of(context);
    return Center(
      child: TextButton(key: const Key('chat-older-retry'), onPressed: ctl.loadOlder, child: Text('${s['olderFailed']}. ${s['retry']}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final all = widget.controller.messages;
    final split = all.indexWhere((m) => !m.stored || m.seq! > _anchor);
    final older = split < 0 ? all.length : split;
    final today = CityTime.now();
    final top = _top();
    // The soft look starts a short thread at the top, as its frames draw it.
    final thread = (ChatSoftLook.of(context) ? TopAlignedScrollView.new : CustomScrollView.new)(
      key: const Key('chat-messages'),
      controller: _scroll,
      reverse: true,
      center: _center,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverList.builder(itemCount: all.length - older, itemBuilder: (_, i) => _row(all, older + i, today)),
        SliverList.builder(key: _center, itemCount: older, itemBuilder: (_, i) => _row(all, older - 1 - i, today)),
        SliverToBoxAdapter(child: Column(children: [?widget.lead, top ?? const SizedBox(height: 4)])),
      ],
    );
    return Stack(
      children: [
        thread,
        if (!_atBottom)
          Positioned(
            right: 12,
            bottom: 12,
            child: Badge(
              isLabelVisible: _missed > 0,
              label: Text('$_missed'),
              backgroundColor: z.danger,
              textColor: z.onDanger,
              child: IconButton.filled(
                key: const Key('chat-to-bottom'),
                tooltip: ChatStrings.of(context)['newMessages'],
                style: IconButton.styleFrom(backgroundColor: z.card, foregroundColor: z.primary, side: BorderSide(color: z.outline)),
                onPressed: () => _scroll.animateTo(_scroll.position.minScrollExtent, duration: ZMotion.enter, curve: ZMotion.standard),
                icon: const Icon(Icons.keyboard_arrow_down_rounded),
              ),
            ),
          ),
      ],
    );
  }
}
