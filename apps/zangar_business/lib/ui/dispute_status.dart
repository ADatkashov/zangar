import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'biz_colors.dart';
import 'strings.dart';

String _statusLabel(Strings s, DisputeStatus status) => switch (status) {
  DisputeStatus.open => s['disputeOpenShort'],
  DisputeStatus.resolved => s['disputeResolvedShort'],
  DisputeStatus.rejected => s['disputeRejectedShort'],
  DisputeStatus.cancelled => s['disputeCancelledShort'],
};

class DisputeHeader extends StatelessWidget {
  const DisputeHeader({
    super.key,
    required this.orderNumber,
    required this.serviceTitle,
    required this.priceLabel,
    required this.resolution,
    required this.status,
  });

  final String orderNumber;
  final String serviceTitle;
  final String? priceLabel;
  final String? resolution;
  final DisputeStatus status;

  Widget _banner(BuildContext context, Strings s) {
    final theme = Theme.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (IconData icon, Color bg, Color fg, String sub) = switch (status) {
      DisputeStatus.open => (
        Icons.chat_bubble_outline,
        dark ? BizColors.dangerSurfaceDark : BizColors.dangerSurface,
        BizColors.danger,
        s['disputeUnderReview'],
      ),
      DisputeStatus.resolved => (Icons.check_circle_outline, BizColors.successSurface, BizColors.success, resolution ?? ''),
      DisputeStatus.rejected => (
        Icons.highlight_off_outlined,
        dark ? BizColors.dangerSurfaceDark : BizColors.dangerSurface,
        BizColors.danger,
        resolution ?? '',
      ),
      DisputeStatus.cancelled => (
        Icons.info_outline,
        Theme.of(context).brightness == Brightness.dark ? BizColors.brandSurfaceDark : BizColors.brandTrack,
        BizColors.brand,
        '',
      ),
    };
    return Container(
      key: const Key('dispute-status-banner'),
      padding: const EdgeInsets.all(ZSpace.sm),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Icon(icon, color: fg, size: 24),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _statusLabel(s, status),
                  style: theme.textTheme.titleSmall?.copyWith(color: fg, fontWeight: FontWeight.w800),
                ),
                if (sub.isNotEmpty) Text(sub, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Icon(Icons.handyman_outlined, color: BizColors.brand, size: 26),
              ),
              const SizedBox(width: ZSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (serviceTitle.isNotEmpty)
                      Text(
                        serviceTitle,
                        key: const Key('dispute-service-title'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    if (orderNumber.isNotEmpty)
                      Text('${s['orderWord']} №$orderNumber', style: theme.textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
                  ],
                ),
              ),
              if (priceLabel != null)
                Text(
                  priceLabel!,
                  key: const Key('dispute-price'),
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          _banner(context, s),
        ],
      ),
    );
  }
}

class DisputeResolution extends StatelessWidget {
  const DisputeResolution({super.key, required this.status, required this.resolution, required this.resolvedAt});

  final DisputeStatus status;
  final String? resolution;
  final DateTime? resolvedAt;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final resolution = this.resolution?.trim() ?? '';
    return ListView(
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        ZCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    _statusLabel(s, status),
                    key: const Key('dispute-resolution-status'),
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const Spacer(),
                  if (resolvedAt != null) Text(formatDayTime(s, resolvedAt!), style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
                ],
              ),
              const SizedBox(height: ZSpace.sm),
              if (resolution.isNotEmpty)
                Text(resolution, key: const Key('dispute-resolution-text'), style: theme.textTheme.bodyLarge)
              else
                Text(
                  s['disputeNoResolution'],
                  key: const Key('dispute-no-resolution'),
                  style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
