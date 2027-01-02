import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/localization/today_loc.dart';
import '../ui/strings.dart';
import 'overview_today_glyph.dart';

/// Surface of every V3.1 block on Today: divider border, card radius.
class TodayCard extends StatelessWidget {
  const TodayCard({super.key, required this.child, this.padding = EdgeInsets.zero});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Material(
      color: z.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: z.divider),
        borderRadius: BorderRadius.circular(z.radiusCard),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// `V3/KPI`; [value] null is an unread figure, shown as a dash.
class TodayKpi {
  const TodayKpi({required this.id, required this.label, required this.note, this.value, this.color, this.onTap});
  final String id;
  final String label;
  final String note;
  final String? value;
  final Color? color;
  final VoidCallback? onTap;
}

class TodayKpiRow extends StatelessWidget {
  const TodayKpiRow({super.key, required this.tiles, required this.gap});
  final List<TodayKpi> tiles;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    return LayoutBuilder(
      builder: (context, bounds) {
        final fit = ((bounds.maxWidth + gap) / (150 * scale + gap)).floor().clamp(1, tiles.length);
        // Never one orphan tile under a full row.
        final perRow = fit == tiles.length || tiles.length % fit != 1 ? fit : fit - 1;
        final rows = [for (var i = 0; i < tiles.length; i += perRow) tiles.skip(i).take(perRow).toList()];
        return Column(
          spacing: gap,
          children: [
            for (final row in rows)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: gap,
                  children: [for (final tile in row) Expanded(child: _tile(z, tile))],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _tile(ZV31 z, TodayKpi tile) => MergeSemantics(
    child: TodayCard(
      key: Key('today-kpi-${tile.id}'),
      child: InkWell(
        onTap: tile.onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(tile.label, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              Text(tile.value ?? '—', style: ZV31Text.headline.copyWith(color: tile.color ?? z.ink)),
              Text(tile.note, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            ],
          ),
        ),
      ),
    ),
  );
}

/// One row of the queue table (desktop) or list (narrow).
class TodayQueue {
  const TodayQueue({
    required this.rowKey,
    required this.glyph,
    required this.title,
    required this.onTap,
    this.shortTitle,
    this.open,
    this.failed = false,
    this.loading = false,
    this.overdue,
    this.hasDeadline = false,
    this.oldest,
  });
  final Key rowKey;
  final TodayGlyph glyph;
  final String title;

  /// Title of the narrow list when the table's one does not fit there.
  final String? shortTitle;
  final VoidCallback onTap;
  final String? open;
  final bool failed;
  final bool loading;

  /// Overdue records; only queues with a server deadline ([hasDeadline]) have it.
  final int? overdue;
  final bool hasDeadline;
  final String? oldest;
}

class TodayQueues extends StatelessWidget {
  const TodayQueues({super.key, required this.queues});
  final List<TodayQueue> queues;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final table = bounds.maxWidth >= 600 && MediaQuery.textScalerOf(context).scale(16) <= 20;
      final z = ZV31.of(context);
      final s = Strings.of(context);
      return TodayCard(
        child: Column(
          children: [
            if (table) ...[_head(z, s), Divider(height: 1, color: z.divider)],
            for (final (i, q) in queues.indexed) ...[
              if (i > 0 && table) Divider(height: 1, color: z.divider),
              table ? _tableRow(z, s, q) : _listRow(z, s, q),
            ],
          ],
        ),
      );
    },
  );

  Widget _cells(Widget name, Widget open, Widget overdue, Widget oldest, Widget chevron) => Row(
    spacing: 12,
    children: [
      Expanded(child: name),
      SizedBox(width: 80, child: open),
      SizedBox(width: 128, child: overdue),
      SizedBox(width: 120, child: oldest),
      SizedBox(width: 20, child: chevron),
    ],
  );

  Widget _head(ZV31 z, Strings s) {
    Widget label(String key) => Text(todayText(s, key), style: ZV31Text.captionStrong.copyWith(color: z.inkMuted));
    return Container(
      color: z.surfaceAlt,
      constraints: const BoxConstraints(minHeight: 40),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: _cells(label('queue'), label('open'), label('overdue'), label('oldest'), const SizedBox()),
    );
  }

  Widget _count(ZV31 z, Strings s, TodayQueue q, TextStyle style) {
    if (q.loading) return const Align(alignment: Alignment.centerLeft, child: ZSkeleton(width: 32));
    if (q.failed) return Text(s['overviewUnavailable'], style: ZV31Text.caption.copyWith(color: z.inkMuted));
    return Text(q.open ?? '—', style: style.copyWith(color: z.ink));
  }

  Widget _overdue(ZV31 z, Strings s, TodayQueue q) {
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    if (!q.hasDeadline) return Text(todayText(s, 'noDeadline'), style: muted);
    final n = q.overdue;
    if (n == null) return Text('—', style: muted);
    if (n == 0) return Text(todayText(s, 'none'), style: muted);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
        decoration: BoxDecoration(color: z.dangerBg, borderRadius: BorderRadius.circular(z.radiusTag)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            Icon(Icons.error_outline, size: 14, color: z.dangerFg),
            Flexible(child: Text(todayTickets(s, n), style: ZV31Text.microStrong.copyWith(color: z.dangerFg))),
          ],
        ),
      ),
    );
  }

  Widget _tableRow(ZV31 z, Strings s, TodayQueue q) => InkWell(
    key: q.rowKey,
    onTap: q.onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: _cells(
          Text(q.title, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
          _count(z, s, q, ZV31Text.subtitle),
          _overdue(z, s, q),
          Text(q.oldest ?? '—', style: ZV31Text.body.copyWith(color: z.ink)),
          ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
        ),
      ),
    ),
  );

  Widget _listRow(ZV31 z, Strings s, TodayQueue q) {
    final note = [
      if ((q.overdue ?? 0) > 0) todayOverdue(s, q.overdue!),
      if (q.oldest != null) '${todayText(s, 'oldestShort')} ${q.oldest}',
    ].join(' · ');
    return TodayRow(
      key: q.rowKey,
      glyph: q.glyph,
      title: q.shortTitle ?? q.title,
      subtitle: note.isEmpty ? null : note,
      trailing: _count(z, s, q, ZV31Text.bodyStrong),
      onTap: q.onTap,
      inset: 16,
    );
  }
}

/// `V3/ListRow` with a 40 px icon tile.
class TodayRow extends StatelessWidget {
  const TodayRow({
    super.key,
    required this.title,
    this.glyph,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.inset = 0,
  });
  final TodayGlyph? glyph;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final double inset;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    // With enlarged text the icon tile would leave no room for the words.
    final tile = glyph != null && MediaQuery.textScalerOf(context).scale(16) <= 24;
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 66),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: inset, vertical: 9),
            child: Row(
              children: [
                if (tile) ...[
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusThumb)),
                    child: TodayGlyphIcon(glyph!, color: z.ink),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    spacing: 2,
                    children: [
                      Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                      if (subtitle != null) Text(subtitle!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 12),
                  ConstrainedBox(constraints: const BoxConstraints(maxWidth: 120), child: trailing!),
                ],
                if (onTap != null) ...[
                  const SizedBox(width: 12),
                  ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
