import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart';
import '../checkout/scope.dart';
import '../ui/strings.dart';
import 'restrictions.dart';
import 'scope.dart';
import 'support_appeals_screen.dart';
import 'support_create_screen.dart';
import 'support_faq_screen.dart';

export 'support_appeals_screen.dart';
export 'support_create_screen.dart';
export 'support_faq_screen.dart';

/// Support hub (ref 41): medallion, intro, and navigation cards to the create form,
/// the appeals list and the FAQ. Quick-contact tiles (call/WhatsApp/email) are absent:
/// no owner-supplied contact config exists — recorded, not faked.
class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ShellScope.of(context).support.load();
    });
  }

  void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  Widget _row(Key key, IconData icon, String title, String subtitle, Widget Function() page) =>
      AccountRow(key: key, icon: icon, label: title, value: subtitle, onTap: () => _push(context, page()));

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return AccountPage(
      title: s['support'],
      backLabel: s['detailsBack'],
      listKey: const Key('support'),
      children: [
        AccountTheme(builder: (context) => Text(s['supportHubIntro'], style: ZV31Text.headline.copyWith(color: ZV31.of(context).ink))),
        const SizedBox(height: 12),
        if (restrictionsApi(CheckoutScope.of(context).api) case final api?) RestrictionSection(api: api),
        AccountCard(children: [
          _row(const Key('support-create'), Icons.add_rounded, s['supportCreateTitle'], s['supportCreateSub'], () => const SupportCreateScreen()),
          _row(const Key('support-appeals'), Icons.inbox_outlined, s['supportMine'], s['supportAppealsSub'], () => const SupportAppealsScreen()),
          _row(const Key('support-faq'), Icons.help_outline_rounded, s['supportFaqTitle'], s['supportFaqSub'], () => const SupportFaqScreen()),
        ]),
      ],
    );
  }
}
