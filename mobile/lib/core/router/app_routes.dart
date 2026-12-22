/// Named routes for the app. Auth stack mirrors the legacy navigation graph:
/// boot/loading → role selection → onboarding → sign up / sign in → app shell.
abstract final class AppRoutes {
  /// App launch entry: the loading screen restores the session and routes to
  /// Home or Role Selection.
  static const boot = '/boot';
  static const roleSelection = '/role-selection';
  static const onboardingClient = '/onboarding/client';
  static const onboardingLawyer = '/onboarding/lawyer';
  static const signIn = '/sign-in';
  static const signUp = '/sign-up';
  static const lawyerSignUp = '/lawyer-sign-up';

  /// Bottom-navigation destinations inside the signed-in shell.
  static const home = '/home';
  static const cases = '/cases';
  static const messages = '/messages';
  static const profile = '/profile';

  // ── Lawyer discovery (nested under the Home branch) ───────────────────
  static const findLawyers = '/home/find-lawyers';
  static const searchHistory = '/home/search-history';
  static const savedAdvocates = '/home/saved-advocates';
  static const lawyerProfilePattern = '/home/lawyers/:lawyerId';

  /// Find Lawyers chat, optionally prefilled with a case description (`q`) or
  /// opened from a stored search-history session (`historyId`).
  static String findLawyersFor({String? query, String? historyId}) {
    final params = <String>[];
    final trimmed = query?.trim() ?? '';
    if (trimmed.isNotEmpty) {
      params.add('q=${Uri.encodeQueryComponent(trimmed)}');
    }
    final id = historyId?.trim() ?? '';
    if (id.isNotEmpty) {
      params.add('historyId=${Uri.encodeQueryComponent(id)}');
    }
    if (params.isEmpty) return findLawyers;
    return '$findLawyers?${params.join('&')}';
  }

  static String lawyerProfile(String lawyerId) =>
      '/home/lawyers/${Uri.encodeComponent(lawyerId)}';

  /// Full-screen Legal Assistant (centre "Ask" button for clients).
  static const assistant = '/assistant';
  static const assistantHistory = '/assistant/history';
  static String assistantLawyerProfile(String lawyerId) =>
      '/assistant/lawyers/${Uri.encodeComponent(lawyerId)}';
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
