import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/ops/content_api.dart';
import '../../localization/loc.dart';

/// The texts of one item or version, one card per language; a missing language says so.
class ContentTexts extends StatelessWidget {
  const ContentTexts({super.key, required this.variants, this.keyPrefix = 'content-text'});
  final ContentVariants variants;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final t = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (final lang in contentLanguages)
        Padding(
          padding: const EdgeInsets.only(bottom: ZSpace.sm),
          child: ZCard(
            key: Key('$keyPrefix-$lang'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(lang.toUpperCase(), style: t.labelLarge),
              if (variants[lang] case final v?) ...[
                SelectableText(v.title, style: t.titleSmall),
                const SizedBox(height: ZSpace.xs),
                SelectableText(v.body),
                if (v.keywords case final k?) Text('${l['mct.keywords']}: $k', style: t.bodySmall),
              ] else
                Text(l['mct.notWritten'], style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
            ]),
          ),
        ),
    ]);
  }
}
