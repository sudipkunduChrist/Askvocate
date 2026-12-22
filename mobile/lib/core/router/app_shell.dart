import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/auth/application/auth_controller.dart';
import '../widgets/app_bottom_nav.dart';
import 'app_routes.dart';

/// Signed-in chrome shared by all bottom-navigation branches.
///
/// Keeps every branch mounted (via [StatefulNavigationShell]) so switching tabs
/// preserves scroll positions and per-tab state.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).session;
    if (session == null) return const SizedBox.shrink();

    final isHome = navigationShell.currentIndex == 0;

    // Mirrors the legacy app's back handling: from any other tab, Back returns
    // to Home; only on Home does Back leave the app (the shell is the root
    // route once signed in).
    return PopScope(
      canPop: isHome,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        navigationShell.goBranch(0);
      },
      child: Scaffold(
        // Keep the scrolling tab content and the bottom bar in separate paint
        // layers so scrolling does not re-rasterize the navigation chrome.
        body: RepaintBoundary(child: navigationShell),
        bottomNavigationBar: RepaintBoundary(
          child: AppBottomNav(
            currentIndex: navigationShell.currentIndex,
            isLawyer: session.role.isLawyer,
            onDestinationSelected: (index) => navigationShell.goBranch(
              index,
              // Tapping the active tab returns to that branch's root.
              initialLocation: index == navigationShell.currentIndex,
            ),
            onAsk: () => context.push(AppRoutes.assistant),
          ),
        ),
      ),
    );
  }
}
