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
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Container(
      key: const Key('pay-banner'),
      padding: EdgeInsets.all(u(34)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(u(40)),
        gradient: LinearGradient(colors: c.bannerGradient),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s['payBannerTitle'], style: zHomeText(size: u(36), weight: FontWeight.w800, color: Colors.white, height: 1.2)),
            SizedBox(height: u(8)),
            Text(s['payBannerBody'], style: zHomeText(size: u(25), color: const Color(0xFFE2D8FF), height: 1.3)),
            SizedBox(height: u(20)),
            FilledButton(
              key: const Key('pay-banner-choose'),
              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF35218F), minimumSize: const Size(48, 48)),
              onPressed: onChoose,
              child: Text(s['payBannerAction']),
            ),
          ]),
        ),
        SizedBox(width: u(20)),
        ExcludeSemantics(child: Icon(Icons.verified_user_outlined, size: u(96), color: Colors.white.withValues(alpha: 0.8))),
      ]),
    );
  }
}
