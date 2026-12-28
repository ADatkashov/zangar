import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/biz_colors.dart';
import '../ui/strings.dart';

/// The company state chip of the profile hub.
class CompanyStatusPill extends StatelessWidget {
  const CompanyStatusPill({super.key, required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final active = status == 'ACTIVE';
    final color = active ? BizColors.success : ZangarColors.of(context).muted;
    return Container(
      key: const Key('company-status'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: active ? BizColors.successSurface : ZangarColors.of(context).skeleton,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(active ? Icons.check_circle : Icons.info_outline, size: 13, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              active ? Strings.of(context)['companyStatusActive'] : status,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
