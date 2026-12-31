import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../ui/pro_chrome.dart';
import '../ui/strings.dart';
import 'profile_me_screen.dart';

String _initials(String name) => name
    .trim()
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .take(2)
    .map((w) => w[0].toUpperCase())
    .join();

/// Personal data page (ref 67): the contract's real fields only, read-only.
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
          // Ref 67 composition (avatar + icon-labeled fields) with the
          // contract's real fields only: name and company, read-only.
          // Surname/patronymic/phone/email/birthdate/city and photo upload
          // have no Pro contract fields and are not faked.
          Center(
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: ProPalette.tile(
                  Theme.of(context).brightness == Brightness.dark,
                ),
                shape: BoxShape.circle,
              ),
              // The initials repeat the name field below.
              child: ExcludeSemantics(
                child: Center(
                  child: Text(
                    _initials(me.name),
                    style: TextStyle(
                      fontFamily: zV31FontFamily,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: ZangarColors.of(context).primary,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: ZSpace.md),
          TextField(
            key: const Key('my-name'),
            readOnly: true,
            controller: TextEditingController(text: me.name),
            decoration: InputDecoration(
              labelText: s['account'],
              prefixIcon: const Icon(Icons.person_outline),
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          TextField(
            key: const Key('my-company'),
            readOnly: true,
            controller: TextEditingController(text: me.partnerName),
            decoration: InputDecoration(
              labelText: s['companyInfo'],
              prefixIcon: const Icon(Icons.apartment_outlined),
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Text(s['myDataNote']),
        ];
      },
    );
  }
}
