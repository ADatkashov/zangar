import 'package:material_ui/material_ui.dart';

import '../ui/strings.dart';
import '../ui/theme.dart';

/// Answers to common questions. There is no support chat yet and the screen says so instead of faking one.
class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  static const _faq = [('faqCancelQ', 'faqCancelA'), ('faqPriceQ', 'faqPriceA'), ('faqProblemQ', 'faqProblemA'), ('faqSignInQ', 'faqSignInA')];

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s['support'])),
      body: ListView(
        key: const Key('support'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(s['supportIntro'], style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: ZSpace.sm),
          for (final (q, a) in _faq)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ZCard(
                padding: EdgeInsets.zero,
                child: ExpansionTile(
                  key: Key('faq-$q'),
                  shape: const Border(),
                  collapsedShape: const Border(),
                  title: Text(s[q], style: Theme.of(context).textTheme.titleMedium),
                  childrenPadding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [Text(s[a])],
                ),
              ),
            ),
          const SizedBox(height: ZSpace.md),
          ZCard(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline, color: z.muted),
              const SizedBox(width: ZSpace.md),
              Expanded(child: Text(s['supportNoChat'], key: const Key('support-no-chat'))),
            ]),
          ),
        ],
      ),
    );
  }
}
