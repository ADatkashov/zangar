import 'package:material_ui/material_ui.dart';

import '../account/account_widgets.dart';
import '../ui/strings_booking.dart' show formatTime;
import 'vertical_module.dart';

/// A direction's entry of the notifications screen, drawn like the home services rows.
class NoticeRow extends StatelessWidget {
  const NoticeRow({super.key, required this.notice});
  final VerticalNotice notice;

  @override
  Widget build(BuildContext context) => AccountRow(
        key: Key('notification-${notice.id}'),
        icon: notice.icon,
        label: notice.title,
        value: notice.showTime ? '${notice.body} · ${formatTime(notice.at)}' : notice.body,
        onTap: () => notice.open(context),
      );
}
