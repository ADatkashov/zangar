import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/biz_states.dart';
import '../ui/v31_work_theme.dart';
import 'onboarding_text.dart';

/// Frame 191: the application could not be read, so the company cannot be opened. [error] is the server's code.
class CompanyOpenFailed extends StatelessWidget {
  const CompanyOpenFailed({super.key, required this.error, required this.onRetry, required this.onSignOut});
  final String error;
  final VoidCallback onRetry;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    String text(String key) => onboardingText(context, key);
    return V31WorkTheme(
      child: Scaffold(
        body: SafeArea(
          child: BizErrorState(title: text('openFailed'), message: text(error == 'offline' ? 'openFailedBody' : error)),
        ),
        bottomNavigationBar: ZV31ActionBar(
          primary: ZV31Button(label: text('retry'), onPressed: onRetry),
          secondary: ZV31Button(label: text('logout'), style: ZV31ButtonStyle.text, medium: true, onPressed: onSignOut),
        ),
      ),
    );
  }
}
