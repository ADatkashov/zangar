import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'localization/moderation_v31_loc.dart';
import 'strings.dart';

typedef ReturnDetails = ({String stage, String reason, List<String> corrections});

/// «Return for changes»: the step, a reason and 1 to 10 corrections, as the server requires. Null when cancelled.
Future<ReturnDetails?> showReturnDialog(BuildContext context) {
  final s = Strings.of(context);
  final title = ModStrings.of(context)['return'];
  final form = GlobalKey<FormState>();
  var stage = 'profile';
  var reason = '';
  var corrections = <String>[];
  List<String> lines(String? v) => (v ?? '').split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
  return showDialog<ReturnDetails>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 472,
        child: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: stage,
                  isExpanded: true,
                  items: [
                    for (final v in ['representative', 'company', 'profile'])
                      DropdownMenuItem(value: v, child: Text(s['applicationStage_$v'])),
                  ],
                  onChanged: (v) => stage = v ?? stage,
                ),
                const SizedBox(height: ZSpace.sm),
                TextFormField(
                  key: const Key('mod-return-reason'),
                  maxLength: 500,
                  onSaved: (v) => reason = v!.trim(),
                  validator: (v) =>
                      v == null || v.trim().isEmpty || v.length > 500 ? s['applicationReasonRequired'] : null,
                  decoration: InputDecoration(labelText: s['applicationReason']),
                ),
                TextFormField(
                  key: const Key('mod-return-corrections'),
                  maxLines: 4,
                  onSaved: (v) => corrections = lines(v),
                  validator: (v) {
                    final items = lines(v);
                    return items.isEmpty || items.length > 10 || items.any((i) => i.length > 240)
                        ? s['applicationCorrectionsLimit']
                        : null;
                  },
                  decoration: InputDecoration(labelText: s['applicationCorrections']),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s['cancel'])),
        FilledButton(
          key: const Key('mod-return-confirm'),
          onPressed: () {
            if (form.currentState?.validate() != true) return;
            form.currentState!.save();
            Navigator.pop(context, (stage: stage, reason: reason, corrections: corrections));
          },
          child: Text(title),
        ),
      ],
    ),
  );
}
