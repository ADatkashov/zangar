import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../services/services_api.dart';
import 'order_presentation.dart' show DeadlineTicker, priceText;
import 'strings.dart';

/// Blocks of the V3.1 Business home «Сегодня · входящие» (BZ-V3-020).

/// Service id to its catalog category title, for services that have a known category.
Map<String, String> serviceCategoryTitles(List<OfferService> services, List<ServiceCategory> categories, String lang) {
  final titles = {for (final c in categories) c.id: c.title(lang)};
  return {for (final s in services) if (titles[s.categoryId] != null) s.id: titles[s.categoryId]!};
}

/// Minutes left to decide, rounded up so the last minute does not read as zero.
int decisionMinutesLeft(DateTime deadline) => (deadline.difference(CityTime.now()).inSeconds + 59) ~/ 60;

/// The ZANGAR Business mark, date and city, and the notification bell with its unread dot.
class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key, required this.subtitle, required this.unread, required this.onNotifications});
  final String subtitle;
  final bool unread;
  final VoidCallback onNotifications;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Semantics(
              header: true,
              label: 'ZANGAR Business',
              excludeSemantics: true,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(width: 26, height: 22, child: CustomPaint(painter: ZangarMarkPainter(z.primary))),
                const SizedBox(width: 6),
                Text('ZANGAR', style: ZV31Text.title.copyWith(color: z.ink, fontWeight: FontWeight.w800)),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                  decoration: BoxDecoration(color: z.primary, borderRadius: BorderRadius.circular(z.radiusTag)),
                  child: Text('BUSINESS', style: ZV31Text.microStrong.copyWith(color: z.onPrimary, letterSpacing: 0.6)),
                ),
              ]),
            ),
          ),
          Text(subtitle, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        ]),
      ),
      ZV31IconButton(key: const Key('tab-notifications'), glyph: ZV31Glyph.bell, label: s['notificationsTitle'], badge: unread, onPressed: onNotifications),
    ]);
  }
}

/// A small filled tag with an icon: the decision countdown.
class _Countdown extends StatelessWidget {
  const _Countdown({required this.deadline, required this.short});
  final DateTime deadline;

  /// «24 мин» instead of «Осталось 24 мин».
  final bool short;

  @override
  Widget build(BuildContext context) => DeadlineTicker(
    deadline: deadline,
    builder: (context) {
      final s = Strings.of(context);
      final z = ZV31.of(context);
      final left = deadline.difference(CityTime.now());
      final expired = left <= Duration.zero;
      final minutes = decisionMinutesLeft(deadline);
      final danger = expired || minutes <= 10;
      final fg = danger ? z.dangerFg : z.warningFg;
      final label = expired ? s['decisionExpired'] : short ? '$minutes ${s['minShort']}' : s['decisionLeft'].replaceAll('{n}', '$minutes');
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: danger ? z.dangerBg : z.warningBg, borderRadius: BorderRadius.circular(z.radiusTag)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.schedule, size: 14, color: fg),
          const SizedBox(width: 4),
          Flexible(child: Text(label, style: ZV31Text.captionStrong.copyWith(color: fg))),
        ]),
      );
    },
  );
}

/// The request to decide first, with the decision on the card. The card itself opens the order.
class UrgentRequestCard extends StatelessWidget {
  const UrgentRequestCard({super.key, required this.order, required this.when, required this.busy, required this.onOpen, this.onAccept, this.onDecline});
  final Order order;
  final String when;
  final bool busy;
  final VoidCallback onOpen;

  /// Both null when the role may not decide.
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final deadline = order.decisionDeadline;
    final price = priceText(s, order);
    final details = [when, if (order.street.trim().isNotEmpty && order.street != '-') order.address, ?order.customerName].join(' · ');
    final soon = deadline == null || decisionMinutesLeft(deadline) <= 10;
    return Material(
      color: z.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: soon ? z.dangerFg : z.warningFg, width: 1.5)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        // The number is not drawn, but it is read aloud (search, DEV UI checks).
        child: Semantics(
          label: order.orderNumber.isEmpty ? null : order.orderNumber,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: ZSpace.sm, runSpacing: ZSpace.xs, children: [
                if (deadline != null) _Countdown(deadline: deadline, short: false) else const SizedBox.shrink(),
                Text(order.urgent ? '${s['urgentOrder']} · ${s['ntf_create']}' : s['ntf_create'], style: ZV31Text.caption.copyWith(color: order.urgent ? z.dangerFg : z.inkMuted)),
              ]),
              const SizedBox(height: ZSpace.sm),
              Wrap(alignment: WrapAlignment.spaceBetween, spacing: ZSpace.sm, children: [
                Text(order.serviceTitle, style: ZV31Text.subtitle.copyWith(color: z.ink, fontWeight: FontWeight.w700)),
                if (price != null) Text(price, style: ZV31Text.subtitle.copyWith(color: z.ink, fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: ZSpace.xs),
              Text(details, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              if (onAccept != null) ...[
                const SizedBox(height: ZSpace.sm),
                LayoutBuilder(
                  builder: (context, bounds) {
                    final decline = OutlinedButton(
                      key: const Key('overview-decline'),
                      onPressed: busy ? null : onDecline,
                      style: OutlinedButton.styleFrom(foregroundColor: z.ink, padding: const EdgeInsets.symmetric(horizontal: 8)),
                      child: Text(s['decline'], textAlign: TextAlign.center),
                    );
                    final accept = FilledButton(
                      key: const Key('overview-accept'),
                      onPressed: busy ? null : onAccept,
                      child: Text(s['incomingAccept'], textAlign: TextAlign.center),
                    );
                    if (bounds.maxWidth / (MediaQuery.textScalerOf(context).scale(14) / 14) < 240) {
                      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [accept, const SizedBox(height: ZSpace.xs), decline]);
                    }
                    return Row(children: [
                      Expanded(flex: 2, child: decline),
                      const SizedBox(width: ZSpace.sm),
                      Expanded(flex: 3, child: accept),
                    ]);
                  },
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// A text link with a chevron; the DEV walker finds the Today summary by exactly this caption.
class _ChevronLink extends StatelessWidget {
  const _ChevronLink(this.action, {super.key, required this.onPressed});
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(onPressed: onPressed, child: Text('$action ›'));
}

/// The outlined card of this screen.
class _Bordered extends StatelessWidget {
  const _Bordered({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Material(
      color: z.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: z.divider)),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

/// One figure of [HomeStats].
class HomeStat {
  const HomeStat(this.value, this.label, {this.warn = false, this.valueKey});
  final String value;
  final String label;
  final bool warn;
  final Key? valueKey;
}

/// The counters of the day in one card, with the way to the full summary.
class HomeStats extends StatelessWidget {
  const HomeStats({super.key, required this.stats, required this.onDetails});
  final List<HomeStat> stats;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return _Bordered(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LayoutBuilder(
            builder: (context, bounds) {
              final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
              final width = bounds.maxWidth / (bounds.maxWidth / scale < 300 ? 2 : stats.length);
              return Wrap(children: [
                for (final stat in stats)
                  SizedBox(
                    width: width,
                    child: MergeSemantics(
                      child: Column(children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(stat.value, key: stat.valueKey, style: ZV31Text.section.copyWith(color: stat.warn ? z.warningFg : z.ink)),
                        ),
                        Text(stat.label, textAlign: TextAlign.center, style: ZV31Text.micro.copyWith(color: z.inkMuted)),
                      ]),
                    ),
                  ),
              ]);
            },
          ),
          Align(
            alignment: Alignment.centerRight,
            child: _ChevronLink(s['detailsMore'], key: const Key('overview-details'), onPressed: onDetails),
          ),
        ]),
      ),
    );
  }
}

/// A bordered row for one more thing that needs attention.
class HomeAttentionRow extends StatelessWidget {
  const HomeAttentionRow({super.key, required this.title, required this.subtitle, this.deadline, this.semanticsLabel, required this.onTap});
  final String title;
  final String subtitle;
  final DateTime? deadline;
  final String? semanticsLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: ZSpace.sm),
      child: _Bordered(
        child: InkWell(
          onTap: onTap,
          child: Semantics(
            label: semanticsLabel,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                    Text(subtitle, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                  ]),
                ),
                const SizedBox(width: ZSpace.sm),
                if (deadline != null) ...[
                  ConstrainedBox(constraints: const BoxConstraints(maxWidth: 130), child: _Countdown(deadline: deadline!, short: true)),
                  const SizedBox(width: ZSpace.xs),
                ],
                ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Section heading with an optional trailing link.
class HomeSection extends StatelessWidget {
  const HomeSection(this.title, {super.key, this.action, this.actionKey, this.onAction});
  final String title;
  final String? action;
  final Key? actionKey;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: ZSpace.md, bottom: ZSpace.xs),
      child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Semantics(header: true, child: Text(title, style: ZV31Text.section.copyWith(color: z.ink))),
        if (action != null) TextButton(key: actionKey, onPressed: onAction, child: Text(action!)),
      ]),
    );
  }
}
