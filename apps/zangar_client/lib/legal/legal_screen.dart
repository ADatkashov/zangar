import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/preference_widgets.dart' show settingsHeader;
import '../ui/strings.dart';

enum LegalDoc { terms, privacy }

/// Draft agreement / privacy text, shipped in the app (no legal-document API). Always labelled as a draft.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.doc});
  final LegalDoc doc;

  static Future<void> open(BuildContext context, LegalDoc doc) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LegalScreen(doc: doc)));

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final name = doc == LegalDoc.terms ? 'legalTerms' : 'legalPrivacy';
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => ZHomeScale(
            unit: ZHomeScale.unitFor(box.maxWidth),
            child: Builder(
              builder: (context) => Column(children: [
                settingsHeader(context, s['${name}Title']),
                Expanded(
                  child: ListView(
                    key: Key('legal-${doc.name}'),
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(12)),
                        child: Text(s['legalDraft'], key: const Key('legal-draft'), style: zHomeText(size: 13, weight: FontWeight.w700, color: c.ink, height: 1.35)),
                      ),
                      const SizedBox(height: 16),
                      SelectableText(s['${name}Body'], style: zHomeText(size: 15, color: c.ink, height: 1.45)),
                    ],
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
