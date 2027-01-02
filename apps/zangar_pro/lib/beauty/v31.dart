import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../app.dart' show proDarkTheme, proLightTheme;
import '../ui/pro_navigation.dart' show proV31BackAppBar;

/// The V3.1 work theme of Pro on a Beauty screen, including one drawn under the Beauty V2 theme of the shell.
class BeautyV31 extends StatelessWidget {
  const BeautyV31({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Theme(data: Theme.of(context).brightness == Brightness.dark ? proDarkTheme() : proLightTheme(), child: child);
}

/// A pushed Beauty screen in V3.1: `V3/AppBar` Back, body and an optional bottom zone.
class BeautyV31Page extends StatelessWidget {
  const BeautyV31Page({super.key, required this.title, required this.body, this.bottom});
  final String title;
  final Widget body;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) => BeautyV31(
    child: Builder(
      builder: (context) => Scaffold(
        appBar: proV31BackAppBar(context, title, backKey: const Key('beauty-back')),
        body: body,
        bottomNavigationBar: bottom == null
            ? null
            // The action rides above the keyboard.
            : Padding(
                padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
                child: SafeArea(minimum: const EdgeInsets.fromLTRB(20, 12, 20, 12), child: bottom!),
              ),
      ),
    ),
  );
}

/// A centred explanation of an empty list.
class BeautyEmptyLine extends StatelessWidget {
  const BeautyEmptyLine(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Text(text, textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: ZV31.of(context).inkMuted)),
  );
}
