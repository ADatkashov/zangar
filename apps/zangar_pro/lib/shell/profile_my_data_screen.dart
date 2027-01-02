import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../ui/pro_v31.dart';
import '../ui/strings.dart';
import 'profile_me_screen.dart';
import 'profile_widgets.dart';

/// Personal data (frame 127:203899): the contract's real fields only, read-only. The frame's sign-in number is not in
/// `/pro/me`, so it is absent.
class ProfileMyDataScreen extends StatelessWidget {
  const ProfileMyDataScreen({super.key, required this.api});

  final JobsApi api;

  @override
  Widget build(BuildContext context) {
    return ProfileMeScreen(
      api: api,
      titleKey: 'myData',
      builder: (context, me) {
        final s = Strings.of(context);
        return [
          ProfileMenuRow(
            key: const Key('my-verification'),
            icon: Icons.check_circle_outline,
            label: s['verificationTitle'],
            subtitle: s[me.verified ? 'verifiedYes' : 'notVerified'],
          ),
          ProfileMenuRow(key: const Key('my-name'), icon: Icons.person_outline, label: me.name, subtitle: s['nameRow']),
          ProfileMenuRow(key: const Key('my-company'), icon: Icons.apartment_outlined, label: me.partnerName, subtitle: s['companyRow']),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, ZSpace.md, 20, 0),
            child: ProNotice(s['myDataNote']),
          ),
        ];
      },
    );
  }
}
