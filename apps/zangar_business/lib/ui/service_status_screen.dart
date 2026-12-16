import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'biz_chrome.dart';
import 'services_screen.dart' show confirmDeactivateService, formatPrice;
import 'strings.dart';

/// Service status (ref 43): cover card with the published pill, the
/// activity switch (deactivation keeps the shared confirmation sheet,
/// ref 44), the publication-period row and 30-day results. Views and
/// order transitions have no analytics endpoint, so their tiles stay
/// «—»; there is no delete-service endpoint, so no delete button is
/// shown. The period row is informational — no scheduling contract
/// exists, hence no chevron.
class ServiceStatusScreen extends StatefulWidget {
  const ServiceStatusScreen({super.key, required this.api, required this.offer, this.categoryName});
  final ServicesApi api;
  final OfferService offer;
  final String? categoryName;

  @override
  State<ServiceStatusScreen> createState() => _ServiceStatusScreenState();
}

class _ServiceStatusScreenState extends State<ServiceStatusScreen> {
  late OfferService _offer = widget.offer;
  ServiceStats? _stats;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    try {
      final stats = await widget.api.serviceStats(_offer.id);
      if (mounted) setState(() => _stats = stats);
    } catch (_) {
      // tiles keep «—»
    }
  }

  Future<void> _toggle(bool toActive) async {
    if (_busy) return;
    final s = Strings.of(context);
    if (!toActive && !await confirmDeactivateService(context, _offer)) return;
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      final updated = await widget.api.setActive(_offer.id, active: toActive);
      if (!mounted) return;
      setState(() {
        _offer = updated;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['svcSaveFailed'])));
    }
  }

  Widget _cover(double size) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final url = _offer.imageUrl;
    Widget fallback() => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(Icons.handyman_outlined, color: Color(0xFF7025EF), size: 40),
        );
    if (url == null || url.isEmpty) return fallback();
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stack) => fallback(),
      ),
    );
  }

  Widget _tile(Strings s, IconData icon, String label, String value, Key key) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Expanded(
      child: Container(
        key: key,
        padding: const EdgeInsets.all(ZSpace.md),
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: const Color(0xFF7025EF), size: 24),
            const SizedBox(height: ZSpace.xs),
            Text(label, style: theme.textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
            Text(value, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = theme.brightness == Brightness.dark;
    final active = _offer.active;
    return Scaffold(
      appBar: BizAppBar(title: Text(s['svcStatusTitle'])),
      body: ListView(
        key: const Key('service-status-screen'),
        padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.lg),
        children: [
          ZCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _cover(112),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _offer.title,
                        key: const Key('svc-status-title'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      if (widget.categoryName != null) ...[
                        const SizedBox(height: ZSpace.xs),
                        Row(
                          children: [
                            const Icon(Icons.layers_outlined, color: Color(0xFF7025EF), size: 18),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                widget.categoryName!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: ZSpace.xs),
                      Text(formatPrice(_offer.priceFrom), style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: ZSpace.sm),
                      ZStatusBadge(
                        key: const Key('svc-status-pill'),
                        kind: active ? ZStatusKind.success : ZStatusKind.neutral,
                        label: active ? s['svcPublishedPill'] : s['svcHiddenPill'],
                      ),
                      const SizedBox(height: ZSpace.sm),
                      Text(active ? s['svcActiveNote'] : s['svcHiddenNote'], style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          ZCard(
            child: Row(
              children: [
                const Icon(Icons.power_settings_new, color: Color(0xFF7025EF), size: 26),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s['svcActivity'], style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                      Text(s['svcActivitySub'], style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
                    ],
                  ),
                ),
                Switch(
                  key: const Key('svc-status-switch'),
                  value: active,
                  onChanged: _busy ? null : _toggle,
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          ZCard(
            key: const Key('svc-status-period'),
            child: Row(
              children: [
                const Icon(Icons.event_available_outlined, color: Color(0xFF7025EF), size: 26),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s['svcPeriod'], style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                      Text(s['svcAlways'], style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Text(s['svcResults30'], style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: ZSpace.sm),
          Row(
            children: [
              _tile(s, Icons.visibility_outlined, s['svcViews'], '—', const Key('svc-status-views')),
              const SizedBox(width: ZSpace.sm),
              _tile(s, Icons.ads_click_outlined, s['svcTransitions'], '—', const Key('svc-status-transitions')),
              const SizedBox(width: ZSpace.sm),
              _tile(s, Icons.shopping_cart_outlined, s['svcStatsTotal'], _stats == null ? '—' : '${_stats!.ordersTotal}', const Key('svc-status-orders')),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          Container(
            padding: const EdgeInsets.all(ZSpace.md),
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, color: Color(0xFF7025EF), size: 22),
                const SizedBox(width: ZSpace.sm),
                Expanded(child: Text(s['svcStatusNote'], style: theme.textTheme.bodyMedium)),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.lg),
          FilledButton.icon(
            key: const Key('svc-status-toggle'),
            onPressed: _busy ? null : () => _toggle(!active),
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md)),
            icon: Icon(active ? Icons.pause_circle_outline : Icons.play_circle_outline),
            label: Text(active ? s['svcTempDeactivate'] : s['svcActivateService']),
          ),
        ],
      ),
    );
  }
}
