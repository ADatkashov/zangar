import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'pro_palette.dart';
import 'strings.dart';

/// Chat rendering of a support/dispute thread (refs 65/79): own messages right in a
/// light-green bubble with the time, the other side left in a grey bubble with an
/// author label and a headset avatar, and a date separator when the day changes.
/// Only server data is shown: author role, body, creation time.
class ThreadBubbles extends StatelessWidget {
  const ThreadBubbles({super.key, required this.messages});
  final List<ThreadMsg> messages;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final children = <Widget>[];
    DateTime? prev;
    for (final m in messages) {
      if (prev == null || !_sameDay(prev, m.createdAt)) {
        children.add(_DateSeparator(label: _dayLabel(s.lang, m.createdAt)));
      }
      prev = m.createdAt;
      children.add(
        m.authorRole == 'pro'
            ? _OwnBubble(message: m)
            : _OtherBubble(message: m, author: _author(s, m.authorRole)),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String _author(Strings s, String role) =>
      role == 'control' ? s['supportName'] : s['customer'];

  static String _dayLabel(String lang, DateTime t) {
    final months = lang == 'kk'
        ? monthsKkLong
        : lang == 'en'
        ? monthsEnLong
        : monthsRuLong;
    return '${t.day} ${months[t.month - 1]} ${t.year}';
  }
}

String _time(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

class _DateSeparator extends StatelessWidget {
  const _DateSeparator({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final line = Expanded(child: Divider(color: z.outline, height: 1));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
      child: Row(
        children: [
          line,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm),
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: z.muted),
            ),
          ),
          line,
        ],
      ),
    );
  }
}

BoxDecoration _bubbleDecoration(Color color) =>
    BoxDecoration(color: color, borderRadius: BorderRadius.circular(18));

class _OwnBubble extends StatelessWidget {
  const _OwnBubble({required this.message});
  final ThreadMsg message;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      key: Key('thread-msg-${message.id}'),
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.78,
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            decoration: _bubbleDecoration(ProPalette.tile(dark)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(message.body, style: t.bodyMedium),
                ),
                const SizedBox(height: 4),
                Text(
                  _time(message.createdAt),
                  style: t.bodySmall?.copyWith(color: z.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OtherBubble extends StatelessWidget {
  const _OtherBubble({required this.message, required this.author});
  final ThreadMsg message;
  final String author;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      key: Key('thread-msg-${message.id}'),
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: ProPalette.tile(dark),
            child: Icon(Icons.headset_mic_outlined, color: z.primary, size: 20),
          ),
          const SizedBox(width: ZSpace.sm),
          Flexible(
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
              decoration: _bubbleDecoration(
                dark ? z.skeleton : const Color(0xFFF0F2F1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    author,
                    style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(message.body, style: t.bodyMedium),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      _time(message.createdAt),
                      style: t.bodySmall?.copyWith(color: z.muted),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(width: MediaQuery.sizeOf(context).width * 0.12),
        ],
      ),
    );
  }
}
