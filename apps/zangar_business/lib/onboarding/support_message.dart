import 'package:material_ui/material_ui.dart';

import 'onboarding_text.dart';

/// The message to support typed by a rejected applicant; null when the dialog is left without sending.
Future<String?> askSupportMessage(BuildContext context) async {
  String text(String key) => onboardingText(context, key);
  String message = '';
  final send = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(text('support')),
      content: TextField(
        maxLength: 1000,
        maxLines: 4,
        decoration: InputDecoration(labelText: text('supportMessage')),
        onChanged: (value) => message = value.trim(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(text('close'))),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(text('send'))),
      ],
    ),
  );
  return send == true ? message : null;
}
