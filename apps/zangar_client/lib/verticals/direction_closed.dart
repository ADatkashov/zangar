import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart' show AccountTheme;
import '../booking/booking_transport.dart' show BookingApiException;
import '../checkout/scope.dart' show HomeNavigation;
import '../ui/strings.dart';

/// Home Services answers this while its direction switch is off: nothing new can be ordered, while orders
/// already placed are served to the end.
bool isDirectionClosed(Object? error) => error is BookingApiException && error.code == 'feature_disabled';

/// The honest closed state (V3.1 127:104698, without its illustration) shown where new business would start.
/// Orders already placed are one tap away.
class DirectionClosedCard extends StatelessWidget {
  const DirectionClosedCard({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return AccountTheme(
      builder: (_) => SizedBox(
        width: double.infinity,
        child: ZV31State.empty(
          key: const Key('direction-closed'),
          glyph: ZV31Glyph.lock,
          title: s['hsClosedTitle'],
          body: s['hsClosedBody'],
          action: s['hsClosedAction'],
          onAction: () {
            Navigator.of(context).popUntil((route) => route.isFirst);
            HomeNavigation.openTab.value = 2;
          },
        ),
      ),
    );
  }
}
