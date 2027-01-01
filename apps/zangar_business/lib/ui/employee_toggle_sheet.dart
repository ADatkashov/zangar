import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'strings.dart';
import 'team_v31.dart';

/// Deactivation (BZ-V3-074) and activation sheet: the named consequence, then the decision.
class EmployeeToggleSheet extends StatelessWidget {
  const EmployeeToggleSheet({super.key, required this.specialist, required this.deactivate});
  final Specialist specialist;
  final bool deactivate;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Material(
      color: z.surface,
      borderRadius: BorderRadius.vertical(top: Radius.circular(z.radiusSheet)),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            deactivate ? s['employeeDeactivateTitle'] : s['employeeActivateTitle'],
                            style: ZV31Text.title.copyWith(color: z.ink),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          (deactivate ? s['empDeactSubtitle'] : s['empToggleActivateBody']).replaceAll('{name}', specialist.name),
                          style: ZV31Text.caption.copyWith(color: z.inkMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  IconButton(
                    key: const Key('employee-toggle-close'),
                    tooltip: s['close'],
                    onPressed: () => Navigator.pop(context, false),
                    style: IconButton.styleFrom(backgroundColor: z.surfaceAlt, fixedSize: const Size(48, 48)),
                    icon: Icon(Icons.close, color: z.ink),
                  ),
                ],
              ),
              if (deactivate) ...[
                const SizedBox(height: 12),
                ZV31ListRow(leading: const TeamIconTile(Icons.info_outline), title: s['empDeactKept']),
              ],
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('employee-toggle-confirm'),
                onPressed: () => Navigator.pop(context, true),
                style: deactivate ? FilledButton.styleFrom(backgroundColor: z.dangerBg, foregroundColor: z.dangerFg) : null,
                child: Text(deactivate ? s['empDeactivateBtn'] : s['empActivateBtn'], textAlign: TextAlign.center),
              ),
              const SizedBox(height: 4),
              TextButton(key: const Key('employee-toggle-cancel'), onPressed: () => Navigator.pop(context, false), child: Text(s['cancel'])),
            ],
          ),
        ),
      ),
    );
  }
}
