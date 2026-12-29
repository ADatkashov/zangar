import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'hours_form.dart';

class HoursScreen extends StatelessWidget {
  const HoursScreen({super.key, required this.api});
  final BeautyApi api;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return BeautyPage(
      title: s['hours'],
      body: BeautyLoad<List<WorkingDay>>(
        load: api.schedule,
        refreshable: false,
        builder: (context, days, _) => HoursForm(
          days: days,
          save: (edited) async {
            final ok = await beautyRun(context, () => api.saveSchedule(edited));
            if (ok && context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['saved'])));
          },
        ),
      ),
    );
  }
}
