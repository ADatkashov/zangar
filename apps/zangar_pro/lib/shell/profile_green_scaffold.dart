import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/pro_v31.dart';

/// Profile sub-screen chrome (Design V2): back tile, title, optional hint line, content and a pinned action.
class ProfileGreenScaffold extends StatelessWidget {
  const ProfileGreenScaffold({super.key, required this.title, required this.body, this.subtitle, this.bottom});

  final String title;
  final String? subtitle;
  final Widget body;

  /// Pinned action area under the content (primary button), if the screen has one.
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final subtitle = this.subtitle;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        leading: const BackButton(),
        title: Semantics(header: true, child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis)),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, ZSpace.sm),
              child: Text(subtitle, style: TextStyle(fontSize: 14, color: z.muted)),
            ),
          Expanded(child: ProV31(child: body)),
          if (bottom != null) SafeArea(top: false, child: bottom!),
        ],
      ),
    );
  }
}
