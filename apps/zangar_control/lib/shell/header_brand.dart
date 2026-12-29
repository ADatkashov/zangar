import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/v2_blocks.dart';
import 'overview_stats.dart';

/// The V2 dashboard header: wordmark over today's date (the console covers every city, so none is named).
class HeaderBrand extends StatelessWidget {
  const HeaderBrand({super.key});

  @override
  Widget build(BuildContext context) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ControlWordmark(),
          Text(
            MaterialLocalizations.of(context).formatFullDate(almatyWallNow(DateTime.now())),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted),
          ),
        ],
      );
}
