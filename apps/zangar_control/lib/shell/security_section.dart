import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_security_api.dart';
import '../ui/strings.dart';
import '../ui/v2_list.dart';
import 'security_card.dart';

/// The operator's own account security (Control Design V2): active sessions and sign-in methods. The reference also
/// shows passkey management and a security policy, which the server does not have.
class SecuritySection extends StatelessWidget {
  const SecuritySection({super.key, required this.api});
  final AccountSecurityApi api;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      body: ListView(
        key: const Key('security-list'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          V2Row(leading: const IconTile(icon: Icons.verified_user_outlined), title: 'Passkey', subtitle: s['secNoPasskey']),
          SecurityCard(api: api),
          const SizedBox(height: ZSpace.sm),
          V2Row(leading: const IconTile(icon: Icons.receipt_outlined), title: s['secPolicy'], subtitle: s['secNoPolicy']),
        ],
      ),
    );
  }
}
