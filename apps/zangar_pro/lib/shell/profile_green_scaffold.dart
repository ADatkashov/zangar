import 'package:material_ui/material_ui.dart';

import '../ui/pro_navigation.dart';
import '../ui/pro_v31.dart';

/// Profile sub-screen chrome (`V3/AppBar` Back): a plain arrow, a centred title, content and a pinned action.
class ProfileGreenScaffold extends StatelessWidget {
  const ProfileGreenScaffold({super.key, required this.title, required this.body, this.bottom});

  final String title;
  final Widget body;

  /// Pinned action area under the content (primary button), if the screen has one.
  final Widget? bottom;

  @override
  Widget build(BuildContext context) => ProV31(
    child: Builder(
      builder: (context) => Scaffold(
        appBar: proV31BackAppBar(context, title),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: body),
            if (bottom != null) SafeArea(top: false, child: bottom!),
          ],
        ),
      ),
    ),
  );
}
