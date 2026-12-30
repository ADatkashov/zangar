import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings_booking.dart' show formatTime;
import 'vertical_module.dart';

/// A direction's entry of the notifications screen, drawn like the home services rows.
class NoticeRow extends StatelessWidget {
  const NoticeRow({super.key, required this.notice, required this.unread});
  final VerticalNotice notice;
  final bool unread;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final radius = BorderRadius.circular(u(22));
    return Material(
      key: Key('notification-${notice.id}'),
      color: c.card,
      shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.cardBorder.withValues(alpha: 0.55))),
      child: InkWell(
        borderRadius: radius,
        onTap: () => notice.open(context),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: u(22), vertical: u(20)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: u(80), height: u(80), decoration: BoxDecoration(color: c.tile, shape: BoxShape.circle), child: Icon(Icons.content_cut_rounded, size: u(44), color: c.icon)),
            SizedBox(width: u(20)),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(notice.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(31), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                SizedBox(height: u(4)),
                Text(notice.body, maxLines: 3, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(27), color: c.hint, height: 1.25)),
              ]),
            ),
            SizedBox(width: u(16)),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(formatTime(notice.at), style: zHomeText(size: u(26), color: c.hint)),
              if (unread) ...[
                SizedBox(height: u(12)),
                Container(width: u(18), height: u(18), decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle)),
              ],
            ]),
          ]),
        ),
      ),
    );
  }
}
