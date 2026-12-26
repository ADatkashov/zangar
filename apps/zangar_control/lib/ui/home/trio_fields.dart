import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../localization/loc.dart';

/// Optional trilingual text: all three languages or none.
class TrioText {
  TrioText(String? ru, String? kk, String? en)
    : controllers = [TextEditingController(text: ru), TextEditingController(text: kk), TextEditingController(text: en)];

  final List<TextEditingController> controllers;

  bool get consistent {
    final filled = controllers.where((c) => c.text.trim().isNotEmpty).length;
    return filled == 0 || filled == controllers.length;
  }

  /// Null when left empty.
  String? _value(int i) {
    final text = controllers[i].text.trim();
    return text.isEmpty ? null : text;
  }

  String? get ru => _value(0);
  String? get kk => _value(1);
  String? get en => _value(2);

  void dispose() {
    for (final c in controllers) {
      c.dispose();
    }
  }
}

class TrioFields extends StatelessWidget {
  const TrioFields({
    super.key,
    required this.keyPrefix,
    required this.caption,
    required this.text,
    required this.maxLength,
    required this.onChanged,
  });
  final String keyPrefix;
  final String caption;
  final TrioText text;
  final int maxLength;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(caption, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: ZSpace.xs),
        for (final (i, lang) in ['ru', 'kk', 'en'].indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.xs),
            child: TextField(
              key: Key('$keyPrefix-$lang'),
              controller: text.controllers[i],
              maxLength: maxLength,
              onChanged: (_) => onChanged(),
              decoration: InputDecoration(
                labelText: lang.toUpperCase(),
                isDense: true,
                errorText: !text.consistent && text.controllers[i].text.trim().isEmpty ? l['hmAllOrNone'] : null,
                errorMaxLines: 2,
              ),
            ),
          ),
      ],
    );
  }
}
