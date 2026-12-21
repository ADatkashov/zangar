import 'onboarding_api.dart';

class OnboardingOptions {
  const OnboardingOptions(this.setup, this.languageCode);
  final OnboardingData? setup;
  final String languageCode;
  List<OnboardingData> items(String name) =>
      (setup?[name] as List? ?? const []).cast<OnboardingData>();

  String nameOf(OnboardingData option) {
    return option[switch (languageCode) {
          'kk' => 'nameKk',
          'en' => 'nameEn',
          _ => 'nameRu',
        }]
        as String;
  }

  String? label(String name, String? slug) {
    for (final item in items(name)) {
      if (item['slug'] == slug) return nameOf(item);
    }
    return slug;
  }
}
