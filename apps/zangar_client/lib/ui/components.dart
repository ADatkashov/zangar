import 'package:material_ui/material_ui.dart';

import '../booking/models.dart';
import 'theme.dart';

/// White bordered card (no heavy shadow), the only card style in the app.
class ZCard extends StatelessWidget {
  const ZCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(ZSpace.md)});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ZColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ZSpace.radius),
        side: const BorderSide(color: ZColors.outline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(ZSpace.radius),
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Master/service photo with an initials fallback. Photos come from the backend (`photoUrl`); none are bundled or hot-linked.
class MasterAvatar extends StatelessWidget {
  const MasterAvatar({super.key, required this.name, this.photoUrl, this.size = 48});
  final String name;
  final String? photoUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initials = name.trim().isEmpty ? '?' : name.trim().split(RegExp(r'\s+')).take(2).map((p) => p[0]).join().toUpperCase();
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: ZColors.skeleton, shape: BoxShape.circle),
      child: Text(initials, style: TextStyle(fontWeight: FontWeight.w700, color: ZColors.ink, fontSize: size * 0.34)),
    );
    final url = photoUrl;
    if (url == null) return Semantics(label: name, child: fallback);
    return Semantics(
      label: name,
      child: ClipOval(
        child: Image.network(url, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status, required this.label});
  final BookingStatus status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (status) {
      BookingStatus.pending => (ZColors.pendingBg, ZColors.pendingFg, Icons.schedule),
      BookingStatus.confirmed => (ZColors.confirmedBg, ZColors.confirmedFg, Icons.check_circle_outline),
      BookingStatus.declined || BookingStatus.cancelled => (ZColors.dangerBg, ZColors.dangerFg, Icons.cancel_outlined),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 18, color: fg),
        const SizedBox(width: 6),
        Flexible(child: Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w700))),
      ]),
    );
  }
}

/// Time chip: selected = indigo, unavailable = grey with strikethrough and a visible reason (never colour alone).
class TimeSlotChip extends StatelessWidget {
  const TimeSlotChip({super.key, required this.label, required this.selected, required this.available, required this.busyLabel, this.onTap});
  final String label;
  final bool selected;
  final bool available;
  final String busyLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = !available ? ZColors.background : (selected ? ZColors.indigo : ZColors.surface);
    final fg = !available ? ZColors.muted : (selected ? Colors.white : ZColors.ink);
    return Semantics(
      button: true,
      selected: selected,
      enabled: available,
      label: available ? label : '$label, $busyLabel',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(ZSpace.radius),
        onTap: available ? onTap : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: ZSpace.minTarget + 8),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(ZSpace.radius),
            border: Border.all(color: selected ? ZColors.indigo : ZColors.outline),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(label,
                style: TextStyle(color: fg, fontWeight: FontWeight.w700, decoration: available ? null : TextDecoration.lineThrough)),
            if (!available) Text(busyLabel, style: const TextStyle(color: ZColors.muted, fontSize: 12)),
          ]),
        ),
      ),
    );
  }
}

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
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(ZSpace.radius),
        onTap: onTap,
        child: Container(
          width: 64,
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? ZColors.indigo : ZColors.surface,
            borderRadius: BorderRadius.circular(ZSpace.radius),
            border: Border.all(color: selected ? ZColors.indigo : ZColors.outline),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(weekday, style: TextStyle(fontSize: 12, color: selected ? Colors.white : ZColors.muted)),
            const SizedBox(height: 2),
            Text(day, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: selected ? Colors.white : ZColors.ink)),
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
          color: ZColors.skeleton,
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

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return ZCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: ZColors.muted),
        const SizedBox(height: ZSpace.sm),
        Text(title, style: t.titleMedium),
        if (body != null) ...[const SizedBox(height: ZSpace.xs), Text(body!, style: t.bodyMedium?.copyWith(color: ZColors.muted))],
        if (actionLabel != null) ...[
          const SizedBox(height: ZSpace.md),
          OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ]),
    );
  }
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
            Text(label, style: t.bodyMedium?.copyWith(color: ZColors.muted)),
            Text(value, style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
          ]),
        ),
        if (onChange != null) TextButton(onPressed: onChange, child: Text(changeLabel ?? '')),
      ]),
    );
  }
}
