import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/assistant/presentation/assistant_history_screen.dart';
import '../../features/assistant/presentation/assistant_screen.dart';
import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/presentation/lawyer_sign_up_screen.dart';
import '../../features/auth/presentation/onboarding_screen.dart';
import '../../features/auth/presentation/role_selection_screen.dart';
import '../../features/auth/presentation/sign_in_screen.dart';
import '../../features/auth/presentation/sign_up_screen.dart';
import '../../features/boot/presentation/boot_screen.dart';
import '../../features/cases/presentation/cases_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/lawyers/presentation/find_lawyers_screen.dart';
import '../../features/lawyers/presentation/lawyer_profile_screen.dart';
import '../../features/lawyers/presentation/saved_advocates_screen.dart';
import '../../features/lawyers/presentation/search_history_screen.dart';
import '../../features/messages/presentation/messages_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/style_guide/presentation/style_guide_screen.dart';
import 'app_routes.dart';
import 'app_shell.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  bool isAuthenticated() => ref.read(authControllerProvider).isAuthenticated;

  /// Signed-out flow screens are skipped once a session is active.
  String? blockWhenSignedIn() => isAuthenticated() ? AppRoutes.home : null;

  /// Signed-in destinations bounce back to role selection when signed out.
  String? requireAuth() => isAuthenticated() ? null : AppRoutes.roleSelection;

  // Re-evaluate redirects whenever the auth status changes (for example a
  // background session check rejecting a cached token) without rebuilding the
  // router.
  final refresh = ValueNotifier<int>(0);
  ref.onDispose(refresh.dispose);
  ref.listen<AuthState>(authControllerProvider, (previous, next) {
    if (previous?.status != next.status) refresh.value++;
  });

  return GoRouter(
    initialLocation: AppRoutes.boot,
    refreshListenable: refresh,
    routes: [
      GoRoute(
        path: '/',
        redirect: (_, _) => AppRoutes.boot,
      ),
      GoRoute(
        path: AppRoutes.boot,
        name: 'boot',
        builder: (context, state) => const BootScreen(),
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

      // Signed-in shell: Home | Cases (Schedule) | Messages | Profile, with
      // the centre "Ask" button for clients in the bottom bar.
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        redirect: (_, _) => requireAuth(),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                name: 'home',
                builder: (context, state) => const HomeScreen(),
                routes: [
                  GoRoute(
                    path: 'find-lawyers',
                    name: 'findLawyers',
                    builder: (context, state) => FindLawyersScreen(
                      initialQuery: state.uri.queryParameters['q'],
                      historyId: state.uri.queryParameters['historyId'],
                    ),
                  ),
                  GoRoute(
                    path: 'search-history',
                    name: 'searchHistory',
                    builder: (context, state) => const SearchHistoryScreen(),
                  ),
                  GoRoute(
                    path: 'saved-advocates',
                    name: 'savedAdvocates',
                    builder: (context, state) => const SavedAdvocatesScreen(),
                  ),
                  GoRoute(
                    path: 'lawyers/:lawyerId',
                    name: 'lawyerProfile',
                    builder: (context, state) => LawyerProfileScreen(
                      lawyerId: state.pathParameters['lawyerId'] ?? '',
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.cases,
                name: 'cases',
                builder: (context, state) => const CasesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.messages,
                name: 'messages',
                builder: (context, state) => const MessagesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profile,
                name: 'profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),

      // Full-screen Legal Assistant pushed above the shell.
      GoRoute(
        path: AppRoutes.assistant,
        name: 'assistant',
        redirect: (_, _) => requireAuth(),
        builder: (context, state) => const AssistantScreen(),
        routes: [
          GoRoute(
            path: 'history',
            name: 'assistantHistory',
            builder: (context, state) => const AssistantHistoryScreen(),
          ),
          GoRoute(
            path: 'lawyers/:lawyerId',
            name: 'assistantLawyerProfile',
            builder: (context, state) => LawyerProfileScreen(
              lawyerId: state.pathParameters['lawyerId'] ?? '',
            ),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.styleGuide,
        name: 'styleGuide',
        builder: (context, state) => const StyleGuideScreen(),
      ),
    ],
  );
});
