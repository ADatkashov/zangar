import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../ui/disputes_screen.dart';
import '../ui/pro_v31.dart';
import '../ui/strings.dart';
import '../ui/support_create_screen.dart';
import '../ui/support_screen.dart';
import 'profile_green_scaffold.dart';
import 'profile_sheets.dart';
import 'profile_widgets.dart';

/// Help page (frame 127:204012): requests, disputes, about and «Создать обращение». The questions and the note about the
/// company administrator under them are not in the frame; they are kept as the only help text of the app.
class ProfileHelpScreen extends StatelessWidget {
  const ProfileHelpScreen({super.key, required this.api});

  final JobsApi api;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ProfileGreenScaffold(
      title: s['helpTitle'],
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
        children: [
          ProfileMenuRow(
            key: const Key('help-requests'),
            icon: Icons.inbox_outlined,
            label: s['supportRequestsTitle'],
            onTap: () => _push(context, SupportScreen(api: api)),
          ),
          ProfileMenuRow(
            key: const Key('help-disputes'),
            icon: Icons.warning_amber_outlined,
            label: s['disputesTitle'],
            onTap: () => _push(context, DisputesScreen(api: api)),
          ),
          ProfileMenuRow(
            key: const Key('help-about'),
            icon: Icons.info_outline,
            label: s['aboutApp'],
            onTap: () => showProfileAbout(context),
          ),
        ],
      ),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(20, ZSpace.sm, 20, 12),
        child: ProV31(
          child: ZV31Button(
            key: const Key('help-write-support'),
            icon: ZV31Glyph.plus,
            label: s['newRequest'],
            onPressed: () => _push(context, CreateRequestScreen(api: api)),
          ),
        ),
      ),
    );
  }

  void _push(BuildContext context, Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
}
