import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';

/// The direct payment promise (ADR-019): the client pays the partner after the work, ZANGAR takes no commission from the client.
class PayAfterWorkBanner extends StatelessWidget {
  const PayAfterWorkBanner({super.key, required this.onChoose});

  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Container(
      key: const Key('pay-banner'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: z.primarySoft, borderRadius: BorderRadius.circular(z.radiusCard)),
      child: Row(spacing: 12, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
            Text(s['payBannerTitle'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
            Text(s['payBannerBody'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            const SizedBox(height: 4),
            ZV31Button(key: const Key('pay-banner-choose'), label: s['payBannerAction'], medium: true, expand: false, onPressed: onChoose),
          ]),
        ),
        ExcludeSemantics(child: Icon(Icons.verified_user_outlined, size: 40, color: z.primary)),
      ]),
    );
  }
}
