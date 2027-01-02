import 'package:material_ui/material_ui.dart';

import '../applications/applications_api.dart';
import '../applications/applications_screen.dart';
import 'moderation_company_view.dart';

/// The queue «New companies» (V3.1 frames 127:246063, 127:251990): applications waiting for a decision.
/// Specialists and reviews are queues of their own.
class ModerationScreen extends StatelessWidget {
  const ModerationScreen({super.key, required this.applications});
  final ApplicationsApi applications;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: CompanyModerationView(
      api: applications,
      tabs: const [],
      allList: (_) => ApplicationsScreen(api: applications, queue: false),
    ),
  );
}
