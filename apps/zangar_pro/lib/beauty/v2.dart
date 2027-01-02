import 'package:material_ui/material_ui.dart';

import '../ui/v2.dart';
import 'v2_theme.dart';

export '../ui/v2.dart';
export 'v2_theme.dart';

/// A pushed Beauty screen: V2 theme, back header, body.
class BeautyPage extends StatelessWidget {
  const BeautyPage({super.key, required this.title, required this.body});
  final String title;
  final Widget body;

  @override
  Widget build(BuildContext context) => BeautyTheme(
    child: Scaffold(
      body: Column(
        children: [
          V2BackHeader(title, backKey: const Key('beauty-back')),
          Expanded(child: body),
        ],
      ),
    ),
  );
}
