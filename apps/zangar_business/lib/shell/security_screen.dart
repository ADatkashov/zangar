import 'package:material_ui/material_ui.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

import '../ui/biz_chrome.dart';

/// «Профиль → Безопасность»: the passkeys of the signed-in account.
class BizSecurityScreen extends StatelessWidget {
  const BizSecurityScreen({super.key, required this.passkeys});
  final Passkeys passkeys;

  @override
  Widget build(BuildContext context) => Scaffold(
        key: const Key('biz-security'),
        body: Column(
          children: [
            BizHeader(title: passkeyText(context, 'security'), onBack: () => Navigator.of(context).maybePop()),
            Expanded(child: PasskeysView(passkeys: passkeys)),
          ],
        ),
      );
}
