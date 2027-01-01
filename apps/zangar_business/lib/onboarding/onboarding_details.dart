import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'onboarding_api.dart';
import 'onboarding_logo.dart';
import 'onboarding_options.dart';
import 'onboarding_step.dart';
import 'onboarding_text.dart';

/// «Изменить» of the company section: its values come from the company and the profile steps.
Future<OnboardingStep?> askCompanySection(BuildContext context) => showZV31Sheet<OnboardingStep>(
  context,
  header: ZV31SheetHeader(title: onboardingText(context, 'edit'), closeLabel: onboardingText(context, 'close')),
  children: (sheet) => [
    for (final step in [OnboardingStep.company, OnboardingStep.profile])
      ZV31ListRow(title: onboardingText(context, step.name), onTap: () => Navigator.pop(sheet, step)),
  ],
);

/// The «Проверьте данные» step (127:140543): what will be submitted, by section. The rows of the frame come first;
/// the other filled values follow, so nothing is sent unseen.
class OnboardingDetails extends StatelessWidget {
  const OnboardingDetails({
    super.key,
    required this.application,
    required this.options,
    required this.logoUrl,
    required this.onEditCompany,
    required this.onEditRepresentative,
  });
  final OnboardingData application;
  final OnboardingOptions options;
  final String? logoUrl;
  final VoidCallback? onEditCompany;
  final VoidCallback? onEditRepresentative;

  @override
  Widget build(BuildContext context) {
    String text(String key) => onboardingText(context, key);
    final company = application['company'] as Map? ?? const {};
    final profile = application['profile'] as Map? ?? const {};
    final rep = application['representative'] as Map? ?? const {};
    final form = company['legalForm'] as String?;
    final name = [rep['lastName'], rep['firstName'], rep['patronymic']].whereType<String>().join(' ');

    List<Widget> lines(List<(String, Object?)> rows) => [
      for (final (label, value) in rows)
        if (value != null && '$value'.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: ZV31SummaryLine(label: text(label), value: '$value'),
          ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ZV31SectionHeader(title: text('company'), action: text('edit'), actionKey: const Key('edit-company'), onAction: onEditCompany),
        if (logoUrl != null) Align(alignment: AlignmentDirectional.centerStart, child: OnboardingLogo(logoUrl!)),
        ...lines([
          ('legalForm', form == null ? null : text(form)),
          (form == 'SOLE_TRADER' ? 'iinBin' : 'bin', company['registrationNumber']),
          ('name', profile['tradeName']),
          ('city', options.label('cities', profile['city'] as String?)),
          ('address', profile['address']),
          ('phone', profile['phone']),
          ('officialName', company['officialName']),
          ('sector', options.label('sectors', company['sector'] as String?)),
          ('whatsapp', profile['whatsapp']),
          ('description', profile['description']),
        ]),
        const Divider(),
        ZV31SectionHeader(
          title: text('representative'),
          action: text('edit'),
          actionKey: const Key('edit-representative'),
          onAction: onEditRepresentative,
        ),
        ...lines([('fullName', name), ('position', rep['position']), ('email', rep['email'])]),
      ],
    );
  }
}
