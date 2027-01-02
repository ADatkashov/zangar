import 'package:material_ui/material_ui.dart';

import 'beauty_strings.dart';

/// Asks for one line of text; null when cancelled.
Future<String?> promptText(BuildContext context,
    {required String title, required String label, required String action, String initial = '', int maxLength = 120}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _Prompt(title: title, label: label, action: action, initial: initial, maxLength: maxLength),
  );
}

class _Prompt extends StatefulWidget {
  const _Prompt({required this.title, required this.label, required this.action, required this.initial, required this.maxLength});
  final String title;
  final String label;
  final String action;
  final String initial;
  final int maxLength;

  @override
  State<_Prompt> createState() => _PromptState();
}

class _PromptState extends State<_Prompt> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: TextField(
          key: const Key('prompt-field'),
          controller: _text,
          autofocus: true,
          maxLength: widget.maxLength,
          decoration: InputDecoration(labelText: widget.label),
          onChanged: (_) => setState(() {}),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(BeautyStrings.of(context)['cancel'])),
          TextButton(
            key: const Key('prompt-ok'),
            onPressed: _text.text.trim().isEmpty ? null : () => Navigator.pop(context, _text.text.trim()),
            child: Text(widget.action),
          ),
        ],
      );
}
