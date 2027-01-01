import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/unsaved_guard.dart';
import 'marketing/phone/phone_parts.dart';

/// Full-page host for the create/edit forms (the references show them as pages
/// with a back arrow inside the shell, not as bottom sheets). Pops with the
/// form's own result (`true` = saved).
///
/// [phoneTitle] gives a phone the V3.1 bar with that title, for a form that then draws no heading of its own.
///
/// [isDirty] is for forms that keep state outside text fields and switches.
Future<bool?> pushFormPage(BuildContext context, Widget form, {bool Function()? isDirty, String? phoneTitle}) =>
    Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => UnsavedChangesGuard(isDirty: isDirty, child: FormPage(form: form, phoneTitle: phoneTitle))),
    );

class FormPage extends StatelessWidget {
  const FormPage({super.key, required this.form, this.phoneTitle});
  final Widget form;
  final String? phoneTitle;

  @override
  Widget build(BuildContext context) {
    if (phoneTitle != null && marketingPhone(context)) {
      return PhonePage(title: phoneTitle!, backKey: const Key('form-back'), child: form);
    }
    return Scaffold(
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(ZSpace.sm, ZSpace.xs, ZSpace.sm, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    key: const Key('form-back'),
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.of(context).maybePop(false),
                  ),
                ),
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 820), child: form),
                ),
              ),
            ],
          ),
        ),
      );
  }
}
