import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_status.dart' show statusLabel;
import 'pro_chrome.dart';
import 'report_order_header.dart';
import 'strings.dart';

/// Order context of the photo screens (refs 46/52): number, service, status and address.
class PhotoOrderCard extends StatelessWidget {
  const PhotoOrderCard({super.key, required this.job});
  final Job job;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final number = job.orderNumber;
    return ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ReportOrderHeader(
            tile: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: ProPalette.tile(Theme.of(context).brightness == Brightness.dark),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.build_outlined, color: z.primary, size: 26),
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  number == null ? job.serviceTitle : s['orderNumberTitle'].replaceAll('{n}', number),
                  style: TextStyle(
                    fontFamily: zV31FontFamily,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: z.ink,
                    height: 1.25,
                  ),
                ),
                if (number != null)
                  Text(job.serviceTitle, style: t.bodyMedium?.copyWith(color: z.muted)),
              ],
            ),
            pill: ProStatusPill(status: job.status, label: statusLabel(s, job.status)),
          ),
          const SizedBox(height: ZSpace.sm),
          Row(
            children: [
              Icon(Icons.location_on_outlined, size: 16, color: z.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  job.address,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodySmall?.copyWith(color: z.muted),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
