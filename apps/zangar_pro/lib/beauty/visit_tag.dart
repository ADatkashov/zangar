import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';

/// The V3.1 status tag of a visit (`127:204180` and the following frames).
ZV31StatusTag visitTag(BeautyStrings s, String status) => switch (status) {
  'assigned' => ZV31StatusTag(s['awaiting'], tone: ZV31Tone.warning),
  'accepted' => ZV31StatusTag(s.status(status), tone: ZV31Tone.info),
  'in_progress' => ZV31StatusTag(s['visitRunning'], tone: ZV31Tone.info),
  'completed' => ZV31StatusTag(s.status(status), tone: ZV31Tone.success),
  'cancelled' || 'declined' || 'no_show' => ZV31StatusTag(s.status(status), tone: ZV31Tone.danger),
  _ => ZV31StatusTag(s.status(status)),
};
