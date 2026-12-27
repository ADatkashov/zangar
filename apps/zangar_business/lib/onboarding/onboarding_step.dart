import 'onboarding_api.dart';

enum OnboardingStep {
  representative,
  company,
  profile,
  review,
  pending,
  rejected,
  active,
}

OnboardingStep onboardingStep(OnboardingData data, {String? policyVersion}) {
  switch (data['status']) {
    case 'SUBMITTED':
    case 'UNDER_REVIEW':
    case 'APPROVED':
      return OnboardingStep.pending;
    case 'REJECTED':
      return OnboardingStep.rejected;
    case 'ACTIVE':
      return OnboardingStep.active;
  }
  switch (data['correctionStage']) {
    case 'representative':
      return OnboardingStep.representative;
    case 'company':
      return OnboardingStep.company;
    case 'profile':
      return OnboardingStep.profile;
  }
  final representative = data['representative'] as Map?;
  if (representative == null ||
      (policyVersion != null &&
          representative['policyVersion'] != policyVersion)) {
    return OnboardingStep.representative;
  }
  if (data['company'] == null) return OnboardingStep.company;
  if (data['profile'] == null) return OnboardingStep.profile;
  return OnboardingStep.review;
}
