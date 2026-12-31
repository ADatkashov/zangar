import 'package:material_ui/material_ui.dart';

import '../account/account_widgets.dart';
import '../ui/strings_booking.dart' show formatTime;
import 'vertical_module.dart';

/// A direction's entry of the notifications screen, drawn like the home services rows.
class NoticeRow extends StatelessWidget {
  const NoticeRow({super.key, required this.notice, required this.unread});
  final VerticalNotice notice;
  final bool unread;

  @override
  Widget build(BuildContext context) => AccountRow(
        key: Key('notification-${notice.id}'),
        icon: Icons.content_cut_rounded,
        label: notice.title,
        value: '${notice.body} · ${formatTime(notice.at)}',
        dot: unread,
        onTap: () => notice.open(context),
      );
}
