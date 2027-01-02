import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../auth/auth_controller.dart';
import '../legal/delete_account_screen.dart';
import '../legal/legal_screen.dart';
import '../shell/scope.dart';
import '../ui/strings.dart';
import '../verticals/vertical_module.dart';
import 'account_widgets.dart';

/// Settings → Privacy (V3.1 127:104434): the documents and, for a signed-in user, account deletion.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final auth = context.dependOnInheritedWidgetOfExactType<ShellScope>()?.auth;
    final signedIn = auth == null || auth.phase == SignInPhase.signedIn;
    Widget section(String text) => AccountTheme(
          builder: (context) => Padding(
            padding: const EdgeInsets.only(top: 20, bottom: 16),
            child: Semantics(header: true, child: Text(text, style: ZV31Text.section.copyWith(color: ZV31.of(context).ink))),
          ),
        );
    return AccountPage(
      listKey: const Key('privacy'),
      title: s['accPrivacy'],
      backLabel: s['detailsBack'],
      children: [
        AccountTheme(builder: (context) {
          final z = ZV31.of(context);
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: z.primarySoft, borderRadius: BorderRadius.circular(z.radiusCard)),
            child: Row(children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: z.surface, shape: BoxShape.circle),
                child: Icon(Icons.verified_user_outlined, size: 24, color: z.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s['accYourData'], style: ZV31Text.title.copyWith(color: z.onPrimarySoft)),
                  Text(s['accYourDataSub'], style: ZV31Text.caption.copyWith(color: z.onPrimarySoft)),
                ]),
              ),
            ]),
          );
        }),
        section(s['accDocuments']),
        AccountCard(children: [
          AccountRow(key: const Key('settings-terms'), icon: Icons.description_outlined, label: s['legalTermsTitle'], onTap: () => LegalScreen.open(context, LegalDoc.terms)),
          AccountRow(key: const Key('settings-privacy'), icon: Icons.verified_user_outlined, label: s['legalPrivacyTitle'], onTap: () => LegalScreen.open(context, LegalDoc.privacy)),
        ]),
        if (signedIn) ...[
          for (final m in VerticalScope.of(context).modules) ...m.privacyRows(context),
          section(s['accAccount']),
          AccountCard(children: [
            AccountRow(key: const Key('privacy-delete-account'), icon: Icons.delete_outline_rounded, label: s['delRow'], onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DeleteAccountScreen()))),
          ]),
        ],
      ],
    );
  }
}
