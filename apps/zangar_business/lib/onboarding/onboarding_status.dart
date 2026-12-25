import 'package:material_ui/material_ui.dart';

import '../ui/biz_colors.dart';
import 'onboarding_api.dart';
import 'onboarding_frame.dart';
import 'onboarding_text.dart';

Widget onboardingNote(BuildContext context, String key) {
  String text(String k) => onboardingText(context, k);
  return Container(
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Theme.of(context).brightness == Brightness.dark
          ? BizColors.brandSurfaceDark
          : BizColors.brandSurface,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, color: BizColors.brand, size: 22),
        const SizedBox(width: 10),
        Expanded(child: Text(text(key))),
      ],
    ),
  );
}

List<Widget> pendingApplication(
  BuildContext context, {
  required OnboardingData application,
  required bool busy,
  required VoidCallback refresh,
  required VoidCallback signOut,
}) {
  String text(String k) => onboardingText(context, k);
  final status = application['status'];
  final submitted = DateTime.tryParse(
    application['submittedAt']?.toString() ?? '',
  )?.toLocal();
  String? date;
  if (submitted != null) {
    const months = {
      'ru': [
        'янв',
        'фев',
        'мар',
        'апр',
        'мая',
        'июн',
        'июл',
        'авг',
        'сен',
        'окт',
        'ноя',
        'дек',
      ],
      'kk': [
        'қаң',
        'ақп',
        'нау',
        'сәу',
        'мам',
        'мау',
        'шіл',
        'там',
        'қыр',
        'қаз',
        'қар',
        'жел',
      ],
      'en': [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ],
    };
    final lang = Localizations.localeOf(context).languageCode;
    final mon = (months[lang] ?? months['ru']!)[submitted.month - 1];
    String two(int n) => n.toString().padLeft(2, '0');
    date =
        '${two(submitted.day)} $mon ${submitted.year}, ${two(submitted.hour)}:${two(submitted.minute)}';
  }
  // Ref 08: vertical timeline — violet check (done), ringed dot (current),
  // hollow ring (upcoming), with the line running through the nodes.
  Widget node(int index) {
    final done = index == 0 || (index == 2 && status == 'APPROVED');
    final current = index == 1 && status != 'SUBMITTED';
    if (done) {
      return Container(
        width: 28,
        height: 28,
        decoration: const BoxDecoration(
          color: BizColors.brand,
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.check, size: 16, color: Colors.white),
      );
    }
    if (current) {
      return Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: BizColors.brand, width: 2.5),
        ),
        child: const Center(
          child: Icon(Icons.circle, size: 11, color: BizColors.brand),
        ),
      );
    }
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant,
          width: 2,
        ),
      ),
    );
  }

  return [
    const OnboardingArt('pending'),
    Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, key) in [
              'submitted',
              'underReview',
              'decision',
              'activation',
            ].indexed) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    children: [
                      node(index),
                      if (index < 3)
                        Container(
                          width: 2,
                          height: 30,
                          color: BizColors.brand
                              .withValues(alpha: 0.35),
                        ),
                    ],
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            text(key),
                            style: TextStyle(
                              fontWeight: index <= 1
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: index <= 1
                                  ? null
                                  : Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                            ),
                          ),
                          if (index == 0 && date != null)
                            Text(
                              date,
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          if (index == 1)
                            Text(
                              text('underReviewSub'),
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    ),
    onboardingNote(context, 'pendingNote'),
    OnboardingButton(
      label: text('refresh'),
      onPressed: busy ? null : refresh,
      icon: Icons.refresh,
      secondary: true,
    ),
    OnboardingButton(
      label: text('logout'),
      onPressed: busy ? null : signOut,
      secondary: true,
    ),
  ];
}

List<Widget> rejectedApplication(
  BuildContext context, {
  required OnboardingData application,
  required bool busy,
  required VoidCallback edit,
  required VoidCallback support,
  required VoidCallback signOut,
}) {
  String text(String k) => onboardingText(context, k);
  return [
    const OnboardingArt('rejected'),
    Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.error_outline,
                  color: BizColors.danger,
                  size: 26,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    text('reason'),
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.error
                    .withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                application['rejectionReason']?.toString() ?? '',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              text('corrections'),
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            for (final correction
                in application['corrections'] as List? ?? const [])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.check_box_outlined,
                      color: BizColors.brand,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(correction.toString())),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
    OnboardingButton(
      label: text('fix'),
      onPressed: busy ? null : edit,
      icon: Icons.edit_outlined,
    ),
    OnboardingButton(
      label: text('support'),
      onPressed: busy ? null : support,
      icon: Icons.chat_outlined,
      secondary: true,
    ),
    OnboardingButton(
      label: text('logout'),
      onPressed: busy ? null : signOut,
      secondary: true,
    ),
  ];
}
