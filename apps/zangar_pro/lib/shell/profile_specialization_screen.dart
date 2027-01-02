import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../ui/pro_v31.dart';
import '../ui/strings.dart';
import 'profile_me_screen.dart';
import 'profile_widgets.dart';

String _experienceLabel(Strings s, int n) {
  final word = switch (s.lang) {
    'ru' =>
      n == 1
          ? s['experienceOne']
          : (n % 10 >= 2 && n % 10 <= 4 && !(n % 100 >= 12 && n % 100 <= 14))
          ? s['experienceFew']
          : s['experienceMany'],
    _ => n == 1 ? s['experienceOne'] : s['experienceMany'],
  };
  return '$n $word';
}

/// Specialization (frame 127:203914): what the company set on the specialist record, read-only.
class ProfileSpecializationScreen extends StatelessWidget {
  const ProfileSpecializationScreen({super.key, required this.api});

  final JobsApi api;

  @override
  Widget build(BuildContext context) {
    return ProfileMeScreen(
      api: api,
      titleKey: 'specialization',
      builder: (context, me) {
        final s = Strings.of(context);
        final specialty = me.specialtyFor(s.lang);
        return [
          if (specialty != null && specialty.isNotEmpty)
            ProfileMenuRow(icon: Icons.build_outlined, label: specialty, subtitle: s['specializationRow']),
          if (me.experienceYears case final years?)
            ProfileMenuRow(icon: Icons.schedule_outlined, label: _experienceLabel(s, years), subtitle: s['experienceRow']),
          ProfileMenuRow(
            icon: Icons.check_circle_outline,
            label: '${me.completedJobs}',
            subtitle: s['completedRow'],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, ZSpace.md, 20, 0),
            child: ProNotice(s['specNote']),
          ),
        ];
      },
    );
  }
}
