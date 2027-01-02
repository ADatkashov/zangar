import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart';
import '../auth/auth_guard.dart';
import '../ui/strings.dart';
import 'support_create_screen.dart';

/// Support FAQ with the original accordion keys and a link to the create-request form (signed-in only).
class SupportFaqScreen extends StatelessWidget {
  const SupportFaqScreen({super.key});

  static const _faq = [('faqCancelQ', 'faqCancelA'), ('faqPriceQ', 'faqPriceA'), ('faqProblemQ', 'faqProblemA'), ('faqSignInQ', 'faqSignInA')];

  void _write(BuildContext context) => AuthGuard.require(
    context,
    reasonKey: 'authGuardSupport',
    action: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SupportCreateScreen())),
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return AccountPage(
      title: s['supportFaqTitle'],
      backLabel: s['detailsBack'],
      listKey: const Key('support-faq-page'),
      children: [
        AccountTheme(
          builder: (context) {
            final z = ZV31.of(context);
            return Column(children: [
              for (final (q, a) in _faq)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  clipBehavior: Clip.antiAlias,
                  child: ExpansionTile(
                    key: Key('faq-$q'),
                    shape: const Border(),
                    collapsedShape: const Border(),
                    title: Text(s[q], style: ZV31Text.subtitle.copyWith(color: z.ink)),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [Text(s[a], style: ZV31Text.body.copyWith(color: z.inkMuted))],
                  ),
                ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: z.primarySoft, borderRadius: BorderRadius.circular(z.radiusCard)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(s['faqNoAnswer'], textAlign: TextAlign.center, style: ZV31Text.section.copyWith(color: z.onPrimarySoft)),
                  const SizedBox(height: 12),
                  FilledButton(key: const Key('faq-write-support'), onPressed: () => _write(context), child: Text(s['supportWrite'])),
                ]),
              ),
            ]);
          },
        ),
      ],
    );
  }
}
