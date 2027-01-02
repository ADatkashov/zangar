import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'beauty_text.dart';

/// V3.1 status tag of a salon visit (the words carry the meaning, not only the colour).
ZV31StatusTag beautyStatusTag(Strings s, String status) => ZV31StatusTag(
      statusLabelOf(s, status),
      showIcon: false,
      tone: switch (status) {
        'pending' => ZV31Tone.warning,
        'completed' => ZV31Tone.success,
        'declined' || 'no_show' => ZV31Tone.danger,
        'cancelled' => ZV31Tone.neutral,
        _ => ZV31Tone.info,
      },
    );
