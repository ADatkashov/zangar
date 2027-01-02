import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

// Figma V3.1 building blocks of the order card: notes, history lines, columns and rows.

/// A muted note block (client comment, operator note).
class OrderQuote31 extends StatelessWidget {
  const OrderQuote31({super.key, required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: ZV31Text.microStrong.copyWith(color: z.inkMuted)),
          const SizedBox(height: 4),
          Text(text, style: ZV31Text.body.copyWith(color: z.ink)),
        ],
      ),
    );
  }
}

/// One line of a vertical order history: a filled check (done), a ring with a dot (current) or an empty ring.
class OrderHistoryLine31 extends StatelessWidget {
  const OrderHistoryLine31({super.key, required this.done, required this.current, required this.title, this.time, this.note});

  final bool done;
  final bool current;
  final String title;
  final String? time;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final mark = done && !current
        ? Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(color: z.primary, shape: BoxShape.circle),
            child: Icon(Icons.check, size: 16, color: z.onPrimary),
          )
        : Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: current ? z.primary : z.controlBorder, width: 2),
            ),
            child: current
                ? Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: z.primary, shape: BoxShape.circle),
                  )
                : null,
          );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          mark,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: (current ? ZV31Text.bodyStrong : ZV31Text.body).copyWith(color: done || current ? z.ink : z.inkMuted)),
                if (note != null) Text(note!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              ],
            ),
          ),
          if (time != null) ...[const SizedBox(width: 8), Text(time!, style: ZV31Text.caption.copyWith(color: z.inkMuted))],
        ],
      ),
    );
  }
}

/// `V3/StatusTag` for an order status; [problem] wins over the status word.
ZV31Tone orderTone(String status) => switch (status) {
  'completed' => ZV31Tone.success,
  'declined' || 'cancelled' => ZV31Tone.danger,
  'en_route' || 'arrived' || 'in_progress' => ZV31Tone.info,
  'pending' => ZV31Tone.warning,
  _ => ZV31Tone.neutral,
};

/// Two columns on a wide screen, one under another otherwise. Both sides are always built.
class OrderColumns31 extends StatelessWidget {
  const OrderColumns31({super.key, required this.start, required this.end, this.startWidth, this.endWidth, this.breakpoint = 900});

  final List<Widget> start;
  final List<Widget> end;

  /// Fixed width of one column; without either the columns share the row.
  final double? startWidth;
  final double? endWidth;
  final double breakpoint;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      Widget column(List<Widget> children) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: children);
      final wide = bounds.maxWidth >= breakpoint && MediaQuery.textScalerOf(context).scale(16) <= 20;
      if (!wide || start.isEmpty || end.isEmpty) return column([...start, ...end]);
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          if (startWidth != null) SizedBox(width: startWidth, child: column(start)) else Expanded(child: column(start)),
          if (endWidth != null) SizedBox(width: endWidth, child: column(end)) else Expanded(child: column(end)),
        ],
      );
    },
  );
}

/// The scrolling body of an order card tab. Its content is one child, so nothing below the fold is left unbuilt.
class OrderTabBody31 extends StatelessWidget {
  const OrderTabBody31({super.key, this.listKey, required this.child});

  final Key? listKey;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final side = MediaQuery.sizeOf(context).width >= 880 ? 24.0 : 16.0;
    return ListView(key: listKey, padding: EdgeInsets.fromLTRB(side, 8, side, 24), children: [child]);
  }
}

/// A square glyph tile with a title and a muted line (`V3/ListRow` inside a card).
class OrderTileRow31 extends StatelessWidget {
  const OrderTileRow31({super.key, required this.glyph, required this.title, this.subtitle, this.body, this.trailing, this.onTap});

  /// The row opens something: it is then drawn with a chevron.
  final VoidCallback? onTap;

  /// A further line in the ink colour.
  final String? body;

  final ZV31Glyph glyph;
  final String title;
  final String? subtitle;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
            child: ZV31Icon(glyph, size: 20, color: z.ink),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                if (subtitle != null) Text(subtitle!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                if (body != null) Text(body!, style: ZV31Text.body.copyWith(color: z.ink)),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), Text(trailing!, style: ZV31Text.bodyStrong.copyWith(color: z.ink))],
          if (onTap != null) ...[const SizedBox(width: 8), ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted)],
        ],
      ),
    );
    return onTap == null
        ? row
        : Semantics(
            button: true,
            child: InkWell(onTap: onTap, child: row),
          );
  }
}

/// `29.12, 16:40`.
String orderWhen31(DateTime d) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)}, ${two(d.hour)}:${two(d.minute)}';
}
