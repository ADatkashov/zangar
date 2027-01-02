import 'package:material_ui/material_ui.dart';

import '../../../marketing/ops/content_api.dart';
import '../../localization/loc.dart';
import 'ops_form.dart';

/// Inputs of one language: title, text and, for SEO/ASO, keywords.
class VariantInputs {
  VariantInputs([ContentVariant? v])
    : title = TextEditingController(text: v?.title ?? ''),
      body = TextEditingController(text: v?.body ?? ''),
      keywords = TextEditingController(text: v?.keywords ?? '');

  final TextEditingController title;
  final TextEditingController body;
  final TextEditingController keywords;

  bool get isEmpty => title.text.trim().isEmpty && body.text.trim().isEmpty;

  ContentVariant value(String type) => (
    title: title.text.trim(),
    body: body.text.trim(),
    keywords: type == 'seo_aso' && keywords.text.trim().isNotEmpty ? keywords.text.trim() : null,
  );

  void dispose() {
    title.dispose();
    body.dispose();
    keywords.dispose();
  }
}

/// A language is either left empty or has a title and a text within the type's limit. [required] makes an entirely
/// empty language invalid too.
List<Widget> variantFields(Loc l, String lang, String type, VariantInputs v, {bool Function()? required, bool keywords = true}) {
  final limit = contentBodyLimits[type] ?? 8000;
  final label = lang.toUpperCase();
  String? check(TextEditingController c, String text) {
    if (text.trim().isEmpty) {
      if (!v.isEmpty) return l['mct.needBoth'];
      return required?.call() == true ? l['mct.needLanguage'] : null;
    }
    return c == v.body && text.trim().length > limit ? l['mo.err.text_too_long'] : null;
  }

  Widget field(String key, TextEditingController c, String caption, int max, int lines) => TextFormField(
    key: Key('content-$lang-$key'),
    controller: c,
    maxLength: max,
    minLines: 1,
    maxLines: lines,
    decoration: InputDecoration(labelText: '$label · $caption'),
    validator: (text) => check(c, text ?? ''),
  );

  return [
    field('title', v.title, l['mct.title'], maxContentTitle, 2),
    field('body', v.body, l['mct.body'], limit, 8),
    if (keywords && type == 'seo_aso') opsField(l, 'content-$lang-keywords', v.keywords, '$label · ${l['mct.keywords']}', max: maxContentKeywords),
  ];
}
