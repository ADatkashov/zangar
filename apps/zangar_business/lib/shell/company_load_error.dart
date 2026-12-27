import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'ref_card.dart';

/// The company hub could not be loaded.
class CompanyLoadError extends StatelessWidget {
  const CompanyLoadError({super.key, required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return RefCard(
      key: const Key('company-error-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['companyLoadFailed'], key: const Key('company-error'), style: t.bodyMedium?.copyWith(color: z.danger, fontWeight: FontWeight.w600)),
          const SizedBox(height: ZSpace.sm),
          TextButton.icon(key: const Key('company-retry'), onPressed: onRetry, icon: const Icon(Icons.refresh), label: Text(s['retry'])),
        ],
      ),
    );
  }
}
