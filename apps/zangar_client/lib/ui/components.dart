import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart' show AccountTheme;

/// Date chip for the 7-day strip.
class DayChip extends StatelessWidget {
  const DayChip({super.key, required this.weekday, required this.day, required this.selected, required this.onTap});
  final String weekday;
  final String day;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$weekday $day',
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(ZSpace.radius),
        onTap: onTap,
        child: Container(
          width: 64,
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? ZangarColors.of(context).primary : ZangarColors.of(context).card,
            borderRadius: BorderRadius.circular(ZSpace.radius),
            border: Border.all(color: selected ? ZangarColors.of(context).primary : ZangarColors.of(context).outline),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(weekday, style: TextStyle(fontSize: 12, color: selected ? Theme.of(context).colorScheme.onPrimary : ZangarColors.of(context).muted)),
            const SizedBox(height: 2),
            Text(day, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: selected ? Theme.of(context).colorScheme.onPrimary : ZangarColors.of(context).ink)),
          ]),
        ),
      ),
    );
  }
}

class SkeletonBlock extends StatelessWidget {
  const SkeletonBlock({super.key, this.width, this.height = 16, this.circle = false});
  final double? width;
  final double height;
  final bool circle;
  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: ZangarColors.of(context).skeleton,
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circle ? null : BorderRadius.circular(6),
        ),
      );
}

/// Loading / empty / error block used by lists and the not-connected state.
class StateMessage extends StatelessWidget {
  const StateMessage({super.key, required this.title, this.body, this.actionLabel, this.onAction, this.icon = Icons.info_outline});
  final String title;
  final String? body;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData icon;

  /// V3.1 state. A connection glyph makes it a failure with an outlined retry; anything else is an empty state.
  @override
  Widget build(BuildContext context) => AccountTheme(
        builder: (_) => SizedBox(
          width: double.infinity,
          child: icon == Icons.wifi_off || icon == Icons.cloud_off_outlined || icon == Icons.link_off
              ? ZV31State.offline(title: title, body: body, action: actionLabel, onAction: onAction)
              : ZV31State.empty(title: title, body: body, action: actionLabel, onAction: onAction),
        ),
      );
}

class SummaryRow extends StatelessWidget {
  const SummaryRow({super.key, required this.label, required this.value, this.onChange, this.changeLabel});
  final String label;
  final String value;
  final VoidCallback? onChange;
  final String? changeLabel;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: t.bodyMedium?.copyWith(color: ZangarColors.of(context).muted)),
            Text(value, style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
          ]),
        ),
        if (onChange != null) Flexible(child: TextButton(onPressed: onChange, child: Text(changeLabel ?? ''))),
      ]),
    );
  }
}
