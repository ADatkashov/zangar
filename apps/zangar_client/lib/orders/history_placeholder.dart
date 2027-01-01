import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart' show AccountTheme;
import '../ui/action_state.dart';
import '../ui/strings.dart';
import 'orders_controller.dart';

/// Loading, not found and failed states of the order history (V3.1 127:104733).
class HistoryPlaceholder extends StatelessWidget {
  const HistoryPlaceholder({super.key, required this.ctl});
  final OrderDetailController ctl;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    if (ctl.loading) return Center(key: const Key('history-loading'), child: Semantics(label: s['rvSending'], child: const CircularProgressIndicator()));
    return AccountTheme(
      builder: (context) => SingleChildScrollView(
        key: const Key('history-error'),
        child: SizedBox(
          width: double.infinity,
          child: ActionState(
            glyph: ctl.notFound ? ZV31Glyph.search : ZV31Glyph.alert,
            title: ctl.notFound ? s['orHNotFound'] : s['orHLoadFailed'],
            body: ctl.notFound ? s['orHLoadFailed'] : null,
            action: s['retry'],
            actionKey: const Key('history-retry'),
            onAction: ctl.load,
          ),
        ),
      ),
    );
  }
}
