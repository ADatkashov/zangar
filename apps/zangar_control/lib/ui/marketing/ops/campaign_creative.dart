import 'package:material_ui/material_ui.dart';

import '../../../marketing/ops/campaigns_api.dart';
import '../../localization/loc.dart';
import 'ops_form.dart';
import 'ops_widgets.dart';

const _languages = ['ru', 'kk', 'en'];

/// The push title and body in three languages. A stored plain string counts as the text of every language.
class CreativeInputs {
  CreativeInputs(this._stored)
    : title = {for (final x in _languages) x: TextEditingController(text: _text(_stored['title'], x))},
      body = {for (final x in _languages) x: TextEditingController(text: _text(_stored['body'], x))};

  final Map<String, dynamic> _stored;
  final Map<String, TextEditingController> title;
  final Map<String, TextEditingController> body;

  static String _text(Object? v, String lang) => switch (v) {
    final String s => s,
    final Map<String, dynamic> m => (m[lang] as String?) ?? '',
    _ => '',
  };

  /// Other creative keys are kept; an empty text removes its key.
  Map<String, Object?> value() {
    final out = <String, Object?>{..._stored}
      ..remove('title')
      ..remove('body');
    for (final (key, fields) in [('title', title), ('body', body)]) {
      final texts = {
        for (final e in fields.entries)
          if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim(),
      };
      if (texts.isNotEmpty) out[key] = texts;
    }
    return out;
  }

  void dispose() {
    for (final c in [...title.values, ...body.values]) {
      c.dispose();
    }
  }
}

List<Widget> creativeFields(Loc l, CreativeInputs inputs) => [
  OpsNote(l['mk.camp.creativeNote']),
  for (final x in _languages) ...[
    opsField(l, 'creative-title-$x', inputs.title[x]!, '${l['mct.title']} (${x.toUpperCase()})', max: pushTitleMax),
    opsField(l, 'creative-body-$x', inputs.body[x]!, '${l['mct.body']} (${x.toUpperCase()})', max: pushBodyMax, lines: 3),
  ],
];
