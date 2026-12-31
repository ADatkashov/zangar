import 'package:zangar_observability/zangar_observability.dart' show DiagnosticsSetting;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

import '../ui/strings.dart';
import '../ui/v31_company_kit.dart';
import '../ui/v31_work_theme.dart';

/// The profile row's action; null (no row) where no passkey scope is installed (widget-test hosts).
VoidCallback? securityOpener(BuildContext context) {
  final passkeys = PasskeyScope.maybeOf(context);
  return passkeys == null ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BizSecurityScreen(passkeys: passkeys)));
}

/// «Настройки → Безопасность» (BZ-V3-133): the biometric lock of this phone and the passkeys of the signed-in
/// account. Only the page frame is this app's; the rows come from the shared Identity packages.
class BizSecurityScreen extends StatelessWidget {
  const BizSecurityScreen({super.key, required this.passkeys});
  final Passkeys passkeys;

  @override
  Widget build(BuildContext context) => V31WorkTheme(
    child: Builder(
      builder: (context) => V31Page(
        key: const Key('biz-security'),
        title: passkeyText(context, 'security'),
        backLabel: Strings.of(context)['back'],
        body: Column(
          children: [
            const DiagnosticsSetting(),
            const AppLockSetting(padding: EdgeInsets.fromLTRB(v31Gutter, ZSpace.md, v31Gutter, 0)),
            Expanded(child: PasskeysView(passkeys: passkeys)),
          ],
        ),
      ),
    ),
  );
}
