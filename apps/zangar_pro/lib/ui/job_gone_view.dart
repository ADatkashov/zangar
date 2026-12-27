import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'pro_chrome.dart';
import 'strings.dart';

/// The open order was taken off this specialist: its actions are gone, the way back stays.
class JobGoneView extends StatelessWidget {
  const JobGoneView({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      key: const Key('job-gone'),
      appBar: AppBar(toolbarHeight: 58, title: const ProBrandRow()),
      body: ZStateView(
        icon: Icons.person_off_outlined,
        title: s['jobGoneTitle'],
        message: s['jobGoneBody'],
        actionLabel: s['jobGoneBack'],
        onAction: () => Navigator.of(context).pop(),
      ),
    );
  }
}
