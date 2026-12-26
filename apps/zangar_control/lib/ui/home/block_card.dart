import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../home/home_models.dart';
import '../localization/loc.dart';
import 'publication_window.dart';

/// One Home block in the layout editor: order, visibility, card count and publication period.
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
    visualDensity: VisualDensity.compact,
    onPressed: widget.editable ? onPressed : null,
    icon: Icon(icon, size: 20),
  );

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final t = Theme.of(context).textTheme;
    final muted = ZangarColors.of(context).muted;
    final b = widget.block;
    final name = l['hm.sec.${b.key}'] == 'hm.sec.${b.key}' ? b.key : l['hm.sec.${b.key}'];
    final stepper = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('${l['hmCards']}:', style: t.bodySmall?.copyWith(color: muted)),
        _icon('home-less', Icons.remove_circle_outline, l['hmFewer'],
            b.limit > HomeBlock.minLimit ? () => widget.onChanged(b.copyWith(limit: b.limit - 1)) : null),
        SizedBox(
          width: 24,
          child: Text('${b.limit}', key: Key('home-limit-${b.key}'), textAlign: TextAlign.center, style: t.titleSmall),
        ),
        _icon('home-more', Icons.add_circle_outline, l['hmMore'],
            b.limit < HomeBlock.maxLimit ? () => widget.onChanged(b.copyWith(limit: b.limit + 1)) : null),
      ],
    );
    return ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (widget.editable)
                ReorderableDragStartListener(
                  index: widget.index,
                  child: Tooltip(
                    message: l['hmDrag'],
                    child: Padding(
                      padding: const EdgeInsets.only(right: ZSpace.sm),
                      child: Icon(Icons.drag_indicator, color: muted),
                    ),
                  ),
                ),
              Expanded(
                child: Text('${widget.index + 1}. $name', style: t.titleSmall?.copyWith(color: b.enabled ? null : muted)),
              ),
              Semantics(
                label: '${l['hmEnabledHint']}: $name',
                child: Switch(
                  key: Key('home-enabled-${b.key}'),
                  value: b.enabled,
                  onChanged: widget.editable ? (v) => widget.onChanged(b.copyWith(enabled: v)) : null,
                ),
              ),
            ],
          ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              stepper,
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _icon('home-up', Icons.arrow_upward, l['hmMoveUp'], widget.index > 0 ? () => widget.onMove(-1) : null),
                  _icon('home-down', Icons.arrow_downward, l['hmMoveDown'],
                      widget.index < widget.count - 1 ? () => widget.onMove(1) : null),
                ],
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: Key('home-period-${b.key}'),
              onPressed: () => setState(() => _open = !_open),
              icon: Icon(_open ? Icons.expand_less : Icons.schedule, size: 18),
              label: Text(cityPeriod(l, b.startsAt, b.endsAt), maxLines: 2),
            ),
          ),
          if (_open)
            PublicationWindow(
              keyPrefix: 'home-window-${b.key}',
              startsAt: b.startsAt,
              endsAt: b.endsAt,
              enabled: widget.editable,
              onChanged: (from, to) => widget.onChanged(b.withPeriod(from, to)),
            ),
        ],
      ),
    );
  }
}
