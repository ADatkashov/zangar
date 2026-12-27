import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'support_layout.dart';

/// Support FAQ with the original accordion keys.
class SupportFaqScreen extends StatelessWidget {
  const SupportFaqScreen({super.key});

  static const _faq = [('faqCancelQ', 'faqCancelA'), ('faqPriceQ', 'faqPriceA'), ('faqProblemQ', 'faqProblemA'), ('faqSignInQ', 'faqSignInA')];

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        bottom: false,
        child: supportScale(context, (context) {
          final u = context.hpx;
          return Column(
            children: [
              supportHeader(context, s['supportFaqTitle']),
              Expanded(
                child: ListView(
                  key: const Key('support-faq-page'),
                  padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(48)),
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(u(32)),
                        border: Border.all(color: c.cardBorder, width: 1.2),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < _faq.length; i++) ...[
                            if (i > 0) Divider(height: 1, indent: u(30), endIndent: u(30), color: c.cardBorder),
                            ExpansionTile(
                              key: Key('faq-${_faq[i].$1}'),
                              shape: const Border(),
                              collapsedShape: const Border(),
                              title: Text(
                                s[_faq[i].$1],
                                style: zHomeText(size: u(29), weight: FontWeight.w700, color: c.ink, height: 1.3),
                              ),
                              childrenPadding: EdgeInsets.fromLTRB(u(30), 0, u(30), u(28)),
                              expandedCrossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s[_faq[i].$2],
                                  style: zHomeText(size: u(28), color: c.hint, height: 1.4),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}
