import 'package:material_ui/material_ui.dart';

import '../ui/biz_colors.dart';
import 'onboarding_api.dart';
import 'onboarding_text.dart';
import 'onboarding_options.dart';
import 'onboarding_logo.dart';

class OnboardingDetails extends StatelessWidget {
  const OnboardingDetails({
    super.key,
    required this.application,
    required this.options,
    required this.logoUrl,
    this.summary = false,
  });
  final OnboardingData application;
  final OnboardingOptions options;
  final String? logoUrl;
  final bool summary;

  @override
  Widget build(BuildContext context) {
    String text(String key) => onboardingText(context, key);
    final company = application['company'] as Map? ?? const {};
    final profile = application['profile'] as Map? ?? const {};
    final rep = application['representative'] as Map? ?? const {};
    final form = company['legalForm'] as String?;
    final rows = <(String, Object?)>[
      if (!summary) ('legalForm', form == null ? null : text(form)),
      (form == 'SOLE_TRADER' ? 'iinBin' : 'bin', company['registrationNumber']),
      if (!summary) ('officialName', company['officialName']),
      ('tradeName', profile['tradeName']),
      if (!summary) ('description', profile['description']),
      ('sector', options.label('sectors', company['sector'] as String?)),
      ('city', options.label('cities', profile['city'] as String?)),
      if (!summary) ...[
        ('address', profile['address']),
        ('phone', profile['phone']),
        ('whatsapp', profile['whatsapp']),
        for (final key in [
          'firstName',
          'lastName',
          'patronymic',
          'email',
          'position',
        ])
          (key, rep[key]),
      ],
    ].where((entry) => entry.$2 != null);
    // Refs 07/10: icon rows — label left / value right on review, stacked
    // label-over-value on the connected summary; sector reads as a pill.
    IconData iconFor(String key) => switch (key) {
      'legalForm' => Icons.storefront_outlined,
      'bin' || 'iinBin' => Icons.apartment_outlined,
      'officialName' || 'tradeName' => Icons.storefront_outlined,
      'description' => Icons.description_outlined,
      'sector' => Icons.grid_view_rounded,
      'city' => Icons.location_on_outlined,
      'address' => Icons.map_outlined,
      'phone' => Icons.call_outlined,
      'whatsapp' => Icons.chat_outlined,
      'email' => Icons.mail_outline,
      'position' => Icons.business_center_outlined,
      _ => Icons.person_outline,
    };
    Widget valueOf(String key, Object value) {
      if (key != 'sector') {
        return Text(
          value.toString(),
          textAlign: summary ? TextAlign.start : TextAlign.end,
        );
      }
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? BizColors.brandSurfaceDark
              : BizColors.brandSurface,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.handyman_outlined,
              size: 15,
              color: BizColors.brand,
            ),
            const SizedBox(width: 5),
            Text(
              value.toString(),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
    }

    final entries = rows.toList();
    if (summary) {
      // Ref 10 lists the company name first, then BIN/sector/city.
      entries.sort((a, b) {
        int rank(String k) => switch (k) {
          'tradeName' => 0,
          'bin' || 'iinBin' => 1,
          'sector' => 2,
          _ => 3,
        };
        return rank(a.$1).compareTo(rank(b.$1));
      });
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (logoUrl != null)
              Align(
                alignment: Alignment.centerLeft,
                child: OnboardingLogo(logoUrl!),
              ),
            for (var i = 0; i < entries.length; i++) ...[
              if (i > 0 && !summary)
                Divider(
                  height: 1,
                  color: Theme.of(context).colorScheme.outlineVariant
                      .withValues(alpha: 0.6),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: summary
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            iconFor(entries[i].$1),
                            color: BizColors.brand,
                            size: 22,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  text(
                                    entries[i].$1 == 'tradeName'
                                        ? 'companyNameLabel'
                                        : entries[i].$1,
                                  ),
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                                valueOf(entries[i].$1, entries[i].$2!),
                              ],
                            ),
                          ),
                        ],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            iconFor(entries[i].$1),
                            color: BizColors.brand,
                            size: 22,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 4,
                            child: Text(
                              text(entries[i].$1),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 6,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: valueOf(entries[i].$1, entries[i].$2!),
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Lilac info note under the review/pending/active cards (refs 07/08/10).
}
