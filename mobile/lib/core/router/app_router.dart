import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/presentation/lawyer_sign_up_screen.dart';
import '../../features/auth/presentation/onboarding_screen.dart';
import '../../features/auth/presentation/role_selection_screen.dart';
import '../../features/auth/presentation/sign_in_screen.dart';
import '../../features/auth/presentation/sign_up_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/style_guide/presentation/style_guide_screen.dart';
import 'app_routes.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  bool isAuthenticated() => ref.read(authControllerProvider).isAuthenticated;

  /// Signed-out flow screens are skipped once a session is active.
  String? blockWhenSignedIn() => isAuthenticated() ? AppRoutes.home : null;

  // Re-evaluate redirects whenever the auth status changes (for example a
  // background session check rejecting a cached token) without rebuilding the
  // router.
  final refresh = ValueNotifier<int>(0);
  ref.onDispose(refresh.dispose);
  ref.listen<AuthState>(authControllerProvider, (previous, next) {
    if (previous?.status != next.status) refresh.value++;
  });

  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refresh,
    routes: [
      GoRoute(
        path: '/',
        redirect: (_, _) => AppRoutes.splash,
      ),
      GoRoute(
        path: AppRoutes.splash,
        name: 'splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.roleSelection,
        name: 'roleSelection',
        redirect: (_, _) => blockWhenSignedIn(),
        builder: (context, state) => const RoleSelectionScreen(),
      ),
      GoRoute(
        path: '/onboarding/:role',
        name: 'onboarding',
        redirect: (context, state) {
          if (isAuthenticated()) return AppRoutes.home;
          final role = state.pathParameters['role'];
          if (role != 'client' && role != 'lawyer') {
            return AppRoutes.roleSelection;
          }
          return null;
        },
        builder: (context, state) => OnboardingScreen(
          isLawyer: state.pathParameters['role'] == 'lawyer',
        ),
      ),
      GoRoute(
        path: AppRoutes.signIn,
        name: 'signIn',
        redirect: (_, _) => blockWhenSignedIn(),
        builder: (context, state) => SignInScreen(
          role: state.uri.queryParameters['role'],
        ),
      ),
      GoRoute(
        path: AppRoutes.signUp,
        name: 'signUp',
        redirect: (_, _) => blockWhenSignedIn(),
        builder: (context, state) => const SignUpScreen(),
      ),
      GoRoute(
        path: AppRoutes.lawyerSignUp,
        name: 'lawyerSignUp',
        redirect: (_, _) => blockWhenSignedIn(),
        builder: (context, state) => const LawyerSignUpScreen(),
      ),
      GoRoute(
        path: AppRoutes.home,
        name: 'home',
        redirect: (_, _) =>
            isAuthenticated() ? null : AppRoutes.roleSelection,
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.styleGuide,
        name: 'styleGuide',
        builder: (context, state) => const StyleGuideScreen(),
      ),
    ],
  );
});
