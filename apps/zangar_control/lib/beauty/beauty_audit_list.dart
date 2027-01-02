import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'beauty_kit.dart';

/// The append-only Beauty audit log, optionally of one target. [embedded] is the short form inside another page.
class BeautyAuditList extends StatelessWidget {
  const BeautyAuditList({super.key, required this.api, this.targetType, this.targetId, this.embedded = false});
  final BeautyControlApi api;
  final String? targetType;
  final String? targetId;
  final bool embedded;

  Widget _row(BuildContext context, ControlAuditEntry e) {
    final s = Strings.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
      child: TwoLine(
        '${e.action} · ${e.targetType} ${e.targetId}',
        [
          visitTime(e.at),
          '${e.actorSubject} (${s['beautyRole_${e.actorRole}']})',
          ?e.reason,
        ].join(' · '),
        bold: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    if (!embedded) {
      return BeautyPaged<ControlAuditEntry>(
        emptyText: s['beautyAuditEmpty'],
        fetch: (page, size) => api.auditLog(targetType: targetType, targetId: targetId, page: page, size: size),
        row: (context, e, _) => _row(context, e),
      );
    }
    return BeautyLoad<BeautyPageOf<ControlAuditEntry>>(
      load: () => api.auditLog(targetType: targetType, targetId: targetId, size: 50),
      builder: (context, data, _) => data.total == 0
          ? Text(s['beautyAuditEmpty'], style: mutedStyle(context))
          : ZCard(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [for (final e in data.items) _row(context, e)],
              ),
            ),
    );
  }
}
