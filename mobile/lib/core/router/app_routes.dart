/// Named routes for the app. Auth stack mirrors the legacy navigation graph:
/// splash → role selection → onboarding → sign up / sign in → (home, Phase 3).
abstract final class AppRoutes {
  static const splash = '/splash';
  static const roleSelection = '/role-selection';
  static const onboardingClient = '/onboarding/client';
  static const onboardingLawyer = '/onboarding/lawyer';
  static const signIn = '/sign-in';
  static const signUp = '/sign-up';
  static const lawyerSignUp = '/lawyer-sign-up';
  static const home = '/home';
  static const styleGuide = '/style-guide';

  static String onboardingFor({required bool isLawyer}) =>
      isLawyer ? onboardingLawyer : onboardingClient;

  static String signUpFor({required bool isLawyer}) =>
      isLawyer ? lawyerSignUp : signUp;

  /// Sign-in carries the role the user came from so "Sign Up" routes back to
  /// the matching registration screen.
  static String signInFor({required bool isLawyer}) =>
      isLawyer ? '$signIn?role=lawyer' : '$signIn?role=client';
}
