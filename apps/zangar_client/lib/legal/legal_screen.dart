import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart';
import '../ui/strings.dart';

enum LegalDoc { terms, privacy }

/// Draft agreement / privacy text (V3.1 127:104454), shipped in the app (no legal-document API). Always labelled as a draft.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.doc});
  final LegalDoc doc;

  static Future<void> open(BuildContext context, LegalDoc doc) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LegalScreen(doc: doc)));

  static final _numbered = RegExp(r'^(\d+)\.\s+');

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final name = doc == LegalDoc.terms ? 'legalTerms' : 'legalPrivacy';
    final paragraphs = s['${name}Body'].split('\n\n');
    // The draft note starts with one word ("Draft.") that the frame shows as its heading.
    final note = s['legalDraft'];
    final dot = note.indexOf('. ');
    return AccountPage(
      listKey: Key('legal-${doc.name}'),
      title: s['${name}Title'],
      backLabel: s['detailsBack'],
      children: [
        AccountTheme(
          builder: (context) => ZV31Banner(
            key: const Key('legal-draft'),
            tone: ZV31Tone.warning,
            glyph: ZV31Glyph.alert,
            title: dot > 0 ? note.substring(0, dot) : null,
            text: dot > 0 ? note.substring(dot + 2) : note,
          ),
        ),
        const SizedBox(height: 12),
        AccountTheme(builder: (context) {
          final z = ZV31.of(context);
          return Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: SelectionArea(
                child: Column(children: [
                  for (final (i, paragraph) in paragraphs.indexed) ...[
                    if (i > 0) const Divider(),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (_numbered.firstMatch(paragraph) case final match?) ...[
                          Container(
                            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: z.primarySoft, shape: BoxShape.circle),
                            child: Text(match[1]!, style: ZV31Text.captionStrong.copyWith(color: z.onPrimarySoft)),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(child: Text(paragraph.replaceFirst(_numbered, ''), style: ZV31Text.body.copyWith(color: z.ink))),
                      ]),
                    ),
                  ],
                ]),
              ),
            ),
          );
        }),
      ],
    );
  }
}
