import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'strings.dart';

/// Refs 56/67: activation/deactivation sheet — named consequence body, a
/// lilac note with the preserved-history bullets, then the decision buttons.
class EmployeeToggleSheet extends StatelessWidget {
  const EmployeeToggleSheet({super.key, required this.specialist, required this.deactivate});
  final Specialist specialist;
  final bool deactivate;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = deactivate ? const Color(0xFFE5484D) : const Color(0xFF067647);
    final bullets = deactivate
        ? [s['empDeactBullet1'], s['empDeactBullet2'], s['empDeactBullet3']]
        : [s['empActBullet1'], s['empActBullet2']];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                key: const Key('employee-toggle-close'),
                tooltip: s['close'],
                onPressed: () => Navigator.pop(context, false),
                icon: Icon(Icons.close, color: colors.muted),
              ),
            ),
            Center(child: Icon(deactivate ? Icons.person_off_outlined : Icons.how_to_reg_outlined, size: 44, color: accent)),
            const SizedBox(height: ZSpace.sm),
            Text(
              deactivate ? s['employeeDeactivateTitle'] : s['employeeActivateTitle'],
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: ZSpace.sm),
            Text(
              (deactivate ? s['empToggleDeactivateBody'] : s['empToggleActivateBody']).replaceAll('{name}', specialist.name),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
            ),
            const SizedBox(height: ZSpace.md),
            Container(
              padding: const EdgeInsets.all(ZSpace.md),
              decoration: BoxDecoration(
                color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, color: Color(0xFF7025EF), size: 22),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final b in bullets)
                          Padding(
                            padding: const EdgeInsets.only(bottom: ZSpace.xs),
                            child: Text('•  $b', style: theme.textTheme.bodyMedium),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: ZSpace.lg),
            FilledButton(
              key: const Key('employee-toggle-confirm'),
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: ZSpace.md),
                backgroundColor: deactivate ? const Color(0xFFE5484D) : null,
              ),
              child: Text(deactivate ? s['empDeactivateBtn'] : s['empActivateBtn']),
            ),
            const SizedBox(height: ZSpace.sm),
            FilledButton.tonal(
              key: const Key('employee-toggle-cancel'),
              onPressed: () => Navigator.pop(context, false),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: ZSpace.md),
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                foregroundColor: Theme.of(context).colorScheme.primary,
              ),
              child: Text(s['cancel']),
            ),
          ],
        ),
      ),
    );
  }
}
