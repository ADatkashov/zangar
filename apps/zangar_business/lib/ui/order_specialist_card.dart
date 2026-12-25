import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'biz_colors.dart';
import 'strings.dart';
import 'order_surface.dart';

/// Opens the dialer for the specialist's own profile number.
Future<void> dialSpecialist(String? phone) async {
  if (phone == null || phone.isEmpty) return;
  try {
    await launchUrl(Uri(scheme: 'tel', path: phone.replaceAll(' ', '')));
  } catch (_) {
    // no dialer on this device: the number stays visible on the card
  }
}

class OrderSpecialistCard extends StatelessWidget {
  const OrderSpecialistCard({
    super.key,
    required this.order,
    required this.specialist,
    required this.stats,
    required this.busy,
    required this.onCall,
    this.onOpen,
  });
  final Order order;
  final Specialist? specialist;
  final SpecialistStats? stats;
  final bool busy;
  final VoidCallback onCall;

  /// Opens the employee profile (ref 18 chevron); null while the specialist record is not loaded.
  final VoidCallback? onOpen;

  String _executorInitials() {
    final name = (order.specialistName ?? '').trim();
    if (name.isEmpty) return '?';
    return name
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => String.fromCharCode(p.runes.first).toUpperCase())
        .join();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return OrderSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.person_outline, color: BizColors.brand, size: 22),
              const SizedBox(width: ZSpace.sm),
              Flexible(
                child: Text(
                  s['executorTitle'],
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          if (order.specialistId == null)
            Text(
              s['noSpecialist'],
              key: const Key('order-specialist'),
              style: t.bodyMedium?.copyWith(color: z.muted),
            )
          else
            Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: Theme.of(context).brightness == Brightness.dark
                      ? BizColors.brandSurfaceDark
                      : BizColors.brandSurface,
                  child: Text(
                    _executorInitials(),
                    style: t.titleMedium?.copyWith(color: BizColors.brand, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: ZSpace.sm),
                Expanded(
                  child: InkWell(
                    key: const Key('order-specialist-open'),
                    onTap: onOpen,
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.specialistName ?? s['noSpecialist'],
                        key: const Key('order-specialist'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      if (specialist?.specialtyFor(s.lang) != null)
                        Text(
                          specialist!.specialtyFor(s.lang)!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodySmall?.copyWith(color: z.muted),
                        ),
                      if (stats != null)
                        Text(
                          '★ ${stats!.ratingAvg == null ? '—' : stats!.ratingAvg!.toStringAsFixed(1).replaceAll('.', s.lang == 'en' ? '.' : ',')} (${stats!.completedOrders} ${s.lang == 'kk'
                              ? s['activityOrder1']
                              : s.lang == 'en'
                              ? (stats!.completedOrders == 1 ? s['activityOrder1'] : s['activityOrder2'])
                              : stats!.completedOrders % 10 == 1 && stats!.completedOrders % 100 != 11
                              ? s['activityOrder1']
                              : stats!.completedOrders % 10 >= 2 && stats!.completedOrders % 10 <= 4 && (stats!.completedOrders % 100 < 10 || stats!.completedOrders % 100 >= 20)
                              ? s['activityOrder2']
                              : s['activityOrder5']})',
                          style: t.bodySmall?.copyWith(color: z.muted),
                        ),
                    ],
                  ),
                  ),
                ),
                if (specialist?.phone != null && specialist!.phone!.isNotEmpty)
                  IconButton(
                    key: const Key('order-call-specialist'),
                    tooltip: s['callCustomer'],
                    onPressed: busy ? null : onCall,
                    icon: const Icon(Icons.call_outlined, color: BizColors.brand),
                    style: IconButton.styleFrom(
                      backgroundColor: Theme.of(context).brightness == Brightness.dark
                          ? BizColors.brandSurfaceDark
                          : BizColors.brandSurface,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                if (onOpen != null)
                  ExcludeSemantics(child: InkWell(onTap: onOpen, child: Icon(Icons.chevron_right, color: z.muted))),
              ],
            ),
        ],
      ),
    );
  }
}
