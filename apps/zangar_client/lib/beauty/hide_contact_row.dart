import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'beauty_store.dart';
import 'beauty_text.dart';
import 'beauty_ui.dart';

/// The client's way to take back the name and phone salons see on bookings made so far.
class HideContactRow extends StatelessWidget {
  const HideContactRow({super.key, required this.store});
  final BeautyStore store;

  Future<void> _hide(BuildContext context) async {
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s['beHideContact']),
        content: Text(s['beHideContactAsk']),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(s['beKeep'])),
          TextButton(key: const Key('hide-contact-yes'), onPressed: () => Navigator.of(context).pop(true), child: Text(s['beHideContactYes'])),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await store.api.eraseContact();
      messenger.showSnackBar(SnackBar(content: Text(s['beHideContactDone'])));
    } on BeautyException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(s, e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: u(18)),
      child: BeautyCard(
        key: const Key('menu-hide-contact'),
        onTap: () => _hide(context),
        child: Row(children: [
          Icon(Icons.visibility_off_outlined, color: c.icon, size: u(52)),
          SizedBox(width: u(20)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s['beHideContact'], style: zHomeText(size: u(31), weight: FontWeight.w800, color: c.ink)),
              Text(s['beHideContactSub'], style: zHomeText(size: u(25), color: c.hint, height: 1.3)),
            ]),
          ),
        ]),
      ),
    );
  }
}
