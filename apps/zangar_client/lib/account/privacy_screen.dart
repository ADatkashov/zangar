import 'package:material_ui/material_ui.dart';

import '../legal/legal_screen.dart';
import '../ui/strings.dart';
import 'account_widgets.dart';

/// Settings → Privacy: the privacy policy and the terms of use.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return AccountPage(
      listKey: const Key('privacy'),
      title: s['accPrivacy'],
      backLabel: s['detailsBack'],
      children: [
        AccountCard(children: [
          AccountRow(key: const Key('settings-privacy'), icon: Icons.privacy_tip_outlined, label: s['legalPrivacyTitle'], onTap: () => LegalScreen.open(context, LegalDoc.privacy)),
          AccountRow(key: const Key('settings-terms'), icon: Icons.description_outlined, label: s['legalTermsTitle'], onTap: () => LegalScreen.open(context, LegalDoc.terms)),
        ]),
      ],
    );
  }
}
