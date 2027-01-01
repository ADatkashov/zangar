import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'beauty_text.dart';

/// V3.1 status tag of a salon visit (the words carry the meaning, not only the colour).
class BeautyStatus extends StatelessWidget {
  const BeautyStatus({super.key, required this.status});
  final String status;

  @override
  Widget build(BuildContext context) => ZV31StatusTag(
        statusLabelOf(Strings.of(context), status),
        showIcon: false,
        tone: switch (status) {
          'pending' => ZV31Tone.warning,
          'completed' => ZV31Tone.success,
          'cancelled' || 'declined' || 'no_show' => ZV31Tone.danger,
          _ => ZV31Tone.info,
        },
      );
}
