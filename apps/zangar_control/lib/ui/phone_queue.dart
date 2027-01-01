import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'dispute_v31.dart' as d;
import 'localization/phone_queue_loc.dart';

/// The V3.1 phone composition of a decision queue (Figma 127:245769, 127:251990): one row of chips, then flat rows.
/// Everything the frames have no place for lives in the sheet behind the last chip.

/// Screens narrower than this use the phone composition.
const phoneQueueWidth = 700.0;

bool phoneQueue(BuildContext context) => MediaQuery.sizeOf(context).width < phoneQueueWidth;

/// The wrapping chip row above the rows.
class QueueChips extends StatelessWidget {
  const QueueChips({super.key, required this.children, this.end = const []});
  final List<Widget> children;

  /// Chips that are not in the frames (the other queue, the sheet); they move to the next line together.
  final List<Widget> end;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 16, 8),
    child: Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ...children,
        if (end.isNotEmpty) Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: end),
      ],
    ),
  );
}

/// The chip that opens the sheet; tinted while one of the filters inside narrows the queue.
class QueueMoreChip extends StatelessWidget {
  const QueueMoreChip({super.key = const Key('queue-more'), required this.onTap, this.active = false});
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) => d.v31Scope(_chip);

  Widget _chip(BuildContext context) {
    final z = ZV31.of(context);
    final label = pq(context, 'more');
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        selected: active,
        label: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(z.radiusChip),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: active ? z.primarySoft : z.surface,
                  border: Border.all(color: active ? z.primary : z.controlBorder),
                  borderRadius: BorderRadius.circular(z.radiusChip),
                ),
                child: Icon(Icons.tune, size: 18, color: active ? z.onPrimarySoft : z.ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The sheet of the secondary filters and actions. [builder] reads the owner's state; [rebuild] redraws the sheet after
/// it changed.
Future<void> showQueueSheet(
  BuildContext context,
  List<Widget> Function(BuildContext sheet, VoidCallback rebuild) builder,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => d.v31Scope(
    (_) => StatefulBuilder(
      builder: (sheet, setSheet) => SingleChildScrollView(
        key: const Key('queue-sheet'),
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(sheet).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: builder(sheet, () => setSheet(() {})),
        ),
      ),
    ),
  ),
);

/// A chip of the row: the shared `V3/Chip`, or with [onClear] a pill with the cross.
class QueueChip extends StatelessWidget {
  const QueueChip({super.key, required this.label, required this.onTap, this.selected = false, this.onClear});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => d.v31Scope(
    (_) => onClear == null
        ? ZV31Chip(label: label, selected: selected, onTap: onTap)
        : d.V31Pill(label: label, selected: selected, onTap: onTap, onClear: onClear),
  );
}

/// How a row's tag reads: waiting (neutral), needs a first look (primary) or a warning.
enum QueueTagTone { neutral, primary, warning }

/// A flat `V3/QueueItem` with its age tag.
class QueueRow extends StatelessWidget {
  const QueueRow({
    super.key,
    required this.over,
    required this.title,
    required this.under,
    required this.onTap,
    this.tag,
    this.tone = QueueTagTone.neutral,
  });
  final String over;
  final String title;
  final String under;
  final VoidCallback onTap;
  final String? tag;
  final QueueTagTone tone;

  @override
  Widget build(BuildContext context) => d.v31Scope(
    (_) => d.V31QueueItem(
      over: over,
      title: title,
      under: under,
      onTap: onTap,
      tag: tag == null
          ? null
          : d.V31Tag(
              label: tag!,
              icon: tone == QueueTagTone.primary ? Icons.info_outline : Icons.schedule,
              tone: switch (tone) {
                QueueTagTone.neutral => d.V31Tone.neutral,
                QueueTagTone.primary => d.V31Tone.primary,
                QueueTagTone.warning => d.V31Tone.warning,
              },
            ),
    ),
  );
}
