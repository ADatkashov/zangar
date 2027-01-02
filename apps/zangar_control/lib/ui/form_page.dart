import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/nested_body.dart';
import '../shell/shell_layout.dart';
import '../shell/shell_page.dart';
import '../shell/unsaved_guard.dart';
import 'marketing/phone/phone_parts.dart';

/// Full-page host for the create/edit forms (the references show them as pages
/// with a back arrow inside the shell, not as bottom sheets). Pops with the
/// form's own result (`true` = saved).
///
/// [phoneTitle] gives a phone the V3.1 bar with that title, for a form that then draws no heading of its own.
///
/// [bare] is for a frame without bottom tabs (9630:427172): on a phone the shell takes its own away.
///
/// [isDirty] is for forms that keep state outside text fields and switches.
///
/// [shellTitle] names the page in the desktop top bar; the form then sees [ShellTitle] and draws no heading.
Future<bool?> pushFormPage(BuildContext context, Widget form, {bool Function()? isDirty, String? phoneTitle, String? shellTitle, bool bare = false}) => Navigator.of(context)
    .push<bool>(
      MaterialPageRoute<bool>(
        settings: bare && marketingPhone(context) ? const RouteSettings(name: ownTabsRoute) : null,
        builder: (_) => UnsavedChangesGuard(
          isDirty: isDirty,
          child: FormPage(form: form, phoneTitle: phoneTitle, shellTitle: shellTitle),
        ),
      ),
    );

class FormPage extends StatelessWidget {
  const FormPage({super.key, required this.form, this.phoneTitle, this.shellTitle});
  final Widget form;
  final String? phoneTitle;
  final String? shellTitle;

  @override
  Widget build(BuildContext context) {
    if (phoneTitle != null && marketingPhone(context)) {
      return PhonePage(title: phoneTitle!, backKey: const Key('form-back'), child: form);
    }
    return ShellPage(
      title: shellTitle,
      backKey: const Key('form-back'),
      builder: (context, inShell) => inShell ? Scaffold(body: ShellTitle(child: form)) : _page(context),
    );
  }

  Widget _page(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(ZSpace.sm, ZSpace.xs, ZSpace.sm, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: IconButton(key: const Key('form-back'), icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.of(context).maybePop(false)),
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
