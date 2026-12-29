import 'package:zangar_observability/zangar_observability.dart' show DiagnosticsSetting;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

import '../ui/biz_chrome.dart';

/// The profile row's action; null (no row) where no passkey scope is installed (widget-test hosts).
VoidCallback? securityOpener(BuildContext context) {
  final passkeys = PasskeyScope.maybeOf(context);
  return passkeys == null ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BizSecurityScreen(passkeys: passkeys)));
}

/// «Профиль → Безопасность»: the biometric lock of this phone and the passkeys of the signed-in account.
class BizSecurityScreen extends StatelessWidget {
  const BizSecurityScreen({super.key, required this.passkeys});
  final Passkeys passkeys;

  @override
  Widget build(BuildContext context) => Scaffold(
        key: const Key('biz-security'),
        body: Column(
          children: [
            BizHeader(title: passkeyText(context, 'security'), onBack: () => Navigator.of(context).maybePop()),
            const DiagnosticsSetting(),
            const AppLockSetting(padding: EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0)),
            Expanded(child: PasskeysView(passkeys: passkeys)),
          ],
        ),
      );
}
