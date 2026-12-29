import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'hours_screen.dart';
import 'media/beauty_media.dart';
import 'media/logo_card.dart';
import 'salon_form.dart';

/// Salon profile: name and address are editable, the city is fixed by ZANGAR.
class SalonScreen extends StatelessWidget {
  const SalonScreen({super.key, required this.api, this.media = const BeautyMedia()});
  final BeautyApi api;
  final BeautyMedia media;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return BeautyPage(
      title: s['salon'],
      body: BeautyLoad<Salon>(
        load: api.salon,
        refreshable: false,
        builder: (context, salon, _) => SalonForm(
          salon: salon,
          logo: LogoCard(api: api, media: media, salon: salon),
          hours: BeautyRows(children: [
            BeautyRow(
              icon: Icons.schedule,
              title: s['hours'],
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HoursScreen(api: api))),
            ),
          ]),
          save: (name, address) async {
            final ok = await beautyRun(context,
                () => api.saveSalon(name: name, address: address, latitude: salon.latitude, longitude: salon.longitude));
            if (ok && context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['saved'])));
          },
        ),
      ),
    );
  }
}
