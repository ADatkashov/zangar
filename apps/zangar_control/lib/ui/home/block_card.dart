import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../home/home_models.dart';
import '../localization/loc.dart';
import '../v31_tabs.dart' show v31PhoneWidth;
import 'publication_window.dart';

/// One row of the Home layout editor (Figma 127:246882, phone 9615:422256): order, visibility, card count and period.
class BlockCard extends StatefulWidget {
  const BlockCard({
    super.key,
    required this.block,
    required this.index,
    required this.count,
    required this.editable,
    required this.onChanged,
    required this.onMove,
  });

  final HomeBlock block;
  final int index;
  final int count;
  final bool editable;
  final ValueChanged<HomeBlock> onChanged;

  /// Moves the block by -1 (up) or +1 (down).
  final ValueChanged<int> onMove;

  @override
  State<BlockCard> createState() => _BlockCardState();
}

class _BlockCardState extends State<BlockCard> {
  late bool _open = !homePeriodValid(widget.block.startsAt, widget.block.endsAt);

  Widget _icon(String key, IconData icon, String tooltip, VoidCallback? onPressed) => IconButton(
    key: Key('$key-${widget.block.key}'),
    tooltip: tooltip,
    onPressed: widget.editable ? onPressed : null,
    icon: Icon(icon, size: 20),
  );

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final z = ZV31.of(context);
    final b = widget.block;
    final name = blockName(l, b.key);
    final wide = MediaQuery.sizeOf(context).width >= v31PhoneWidth && MediaQuery.textScalerOf(context).scale(16) <= 20;
    final period = b.startsAt == null && b.endsAt == null ? l['hmNoTimeLimit'] : cityPeriod(l, b.startsAt, b.endsAt);

    final handle = widget.editable
        ? ReorderableDragStartListener(
            index: widget.index,
            child: Tooltip(
              message: l['hmDrag'],
              child: SizedBox(
                width: wide ? 48 : 32,
                height: 48,
                child: Icon(Icons.drag_indicator, color: z.inkMuted),
              ),
            ),
          )
        : const SizedBox(width: 12);
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          wide ? name : '${widget.index + 1}. $name',
          style: ZV31Text.bodyStrong.copyWith(color: b.enabled ? z.ink : z.inkMuted),
        ),
        InkWell(
          key: Key('home-period-${b.key}'),
          onTap: () => setState(() => _open = !_open),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 32),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    '${l['hmCards']}: ${b.limit} · $period',
                    style: ZV31Text.caption.copyWith(color: z.inkMuted),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(_open ? Icons.expand_less : Icons.expand_more, size: 16, color: z.inkMuted),
              ],
            ),
          ),
        ),
      ],
    );
    final controls = [
      _icon('home-less', Icons.remove_circle_outline, l['hmFewer'],
          b.limit > HomeBlock.minLimit ? () => widget.onChanged(b.copyWith(limit: b.limit - 1)) : null),
      ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 24),
        child: Text('${b.limit}',
            key: Key('home-limit-${b.key}'), textAlign: TextAlign.center, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
      ),
      _icon('home-more', Icons.add_circle_outline, l['hmMore'],
          b.limit < HomeBlock.maxLimit ? () => widget.onChanged(b.copyWith(limit: b.limit + 1)) : null),
      const SizedBox(width: 8),
      _icon('home-up', Icons.arrow_upward, l['hmMoveUp'], widget.index > 0 ? () => widget.onMove(-1) : null),
      _icon('home-down', Icons.arrow_downward, l['hmMoveDown'],
          widget.index < widget.count - 1 ? () => widget.onMove(1) : null),
    ];
    final toggle = Semantics(
      label: '${l['hmEnabledHint']}: $name',
      child: Switch(
        key: Key('home-enabled-${b.key}'),
        value: b.enabled,
        onChanged: widget.editable ? (v) => widget.onChanged(b.copyWith(enabled: v)) : null,
      ),
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: wide ? 16 : 4, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              handle,
              const SizedBox(width: 8),
              Expanded(child: text),
              if (wide && widget.editable) ...controls,
              const SizedBox(width: 12),
              toggle,
            ],
          ),
          if (!wide && widget.editable) Row(mainAxisAlignment: MainAxisAlignment.end, children: controls),
          if (_open)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PublicationWindow(
                keyPrefix: 'home-window-${b.key}',
                startsAt: b.startsAt,
                endsAt: b.endsAt,
                enabled: widget.editable,
                onChanged: (from, to) => widget.onChanged(b.withPeriod(from, to)),
              ),
            ),
        ],
      ),
    );
  }
}

String blockName(Loc l, String key) => l['hm.sec.$key'] == 'hm.sec.$key' ? key : l['hm.sec.$key'];
