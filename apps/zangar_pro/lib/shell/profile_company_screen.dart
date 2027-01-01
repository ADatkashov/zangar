import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../ui/pro_v31.dart';
import '../ui/strings.dart';
import '../ui/work_schedule_screen.dart';
import 'profile_me_screen.dart';
import 'profile_widgets.dart';

/// Company (frame 127:203907): the company the specialist belongs to, read-only. `/pro/me` carries the name only.
class ProfileCompanyScreen extends StatelessWidget {
  const ProfileCompanyScreen({super.key, required this.api});

  final JobsApi api;

  @override
  Widget build(BuildContext context) {
    return ProfileMeScreen(
      api: api,
      titleKey: 'companyRow',
      builder: (context, me) {
        final s = Strings.of(context);
        return [
          ProfileMenuRow(
            key: const Key('company-name'),
            icon: Icons.apartment_outlined,
            label: me.partnerName,
            subtitle: s['yourCompany'],
          ),
          ProfileMenuRow(
            key: const Key('company-schedule-row'),
            icon: Icons.calendar_today_outlined,
            label: s['companyScheduleRow'],
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => WorkScheduleScreen(api: api, me: me, days: null, onMeChanged: (_) {}, loadDays: true),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, ZSpace.md, 20, 0),
            child: ProNotice(s['companyManagedNote']),
          ),
        ];
      },
    );
  }
}
