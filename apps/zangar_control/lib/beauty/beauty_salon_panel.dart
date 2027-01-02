import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/amount_format.dart';
import '../ui/people_v31.dart';
import '../ui/strings.dart';
import 'beauty_kit.dart';
import 'beauty_labels.dart';

/// Asks the reason (required to suspend) and suspends or restores the target called [name]. True when the server
/// accepted it.
Future<bool> moderateBeauty(
  BuildContext context,
  BeautyControlApi api,
  BeautyModerated kind,
  String id, {
  required String name,
  required bool restore,
}) async {
  final s = Strings.of(context);
  final reason = await askReason(
    context,
    title: s[restore ? 'beautyRestoreTitle' : 'beautySuspendTitle'],
    required: !restore,
    action: s[restore ? 'beautyRestore' : 'beautySuspend'],
    body: s['beautyFor_${kind.name}'].replaceFirst('{name}', name),
    hint: restore ? null : s['beautyReasonExample'],
    danger: !restore,
  );
  if (reason == null || !context.mounted) return false;
  return runBeauty(
    context,
    () => restore ? api.restore(kind, id, reason: reason.isEmpty ? null : reason) : api.suspend(kind, id, reason),
  );
}

/// "4 из 4": how many of a salon's masters take appointments.
String acceptingOf(Strings s, ControlSalonDetail data) {
  final accepting = data.specialists.where((m) => m.active && m.available && !m.suspended).length;
  return '$accepting ${s['beautyOf']} ${data.specialists.length}';
}

/// "4,8 · Отзывы: 37", or a dash before the first review.
String ratingLine(Strings s, ControlSalonDetail data) => data.ratingCount == 0
    ? '—'
    : '${beautyRating(s, data.ratingAverage!)} · ${s['beautyReviewsCount']}: ${data.ratingCount}';

/// The selected salon beside the registry (V3.1 127:247763). The counts the list lacks come from the salon itself.
class BeautySalonPanel extends StatelessWidget {
  const BeautySalonPanel({
    super.key,
    required this.api,
    required this.salon,
    required this.city,
    required this.canModerate,
    required this.onOpen,
    required this.onChanged,
  });
  final BeautyControlApi api;
  final ControlSalon salon;
  final String city;
  final bool canModerate;
  final VoidCallback onOpen;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return PSidePanel(
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            key: const Key('beauty-salon-open'),
            style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(64, 48))),
            onPressed: onOpen,
            child: Text(s['beautyOpenProfile']),
          ),
          if (canModerate) ...[
            const SizedBox(height: 8),
            TextButton(
              key: Key('beauty-${salon.suspended ? 'restore' : 'suspend'}-${salon.id}'),
              style: salon.suspended ? outlineButton(context) : dangerSoftButton(context),
              onPressed: () async {
                if (await moderateBeauty(context, api, BeautyModerated.partners, salon.id,
                    name: salon.name, restore: salon.suspended)) {
                  onChanged();
                }
              },
              child: Text(s[salon.suspended ? 'beautyRestore' : 'beautySuspend']),
            ),
          ],
        ],
      ),
      children: [
        Text(salon.name, style: ZV31Text.subtitle.copyWith(color: z.ink)),
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerLeft, child: salonTag(s, salon)),
        PLine(s['beautyCity'], city),
        PLine(s['beautyAddress'], salon.address ?? '—'),
        BeautyLoad<ControlSalonDetail>(
          load: () => api.salon(salon.id),
          builder: (context, data, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PLine(s['beautyAllAppointments'], groupAmount(data.appointments)),
              PLine(s['beautyRating'], ratingLine(s, data)),
              PLine(s['beautyAccepting'], acceptingOf(s, data)),
            ],
          ),
        ),
      ],
    );
  }
}
