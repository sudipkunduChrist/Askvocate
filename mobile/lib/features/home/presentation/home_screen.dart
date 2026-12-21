import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_backdrop.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/app_loader.dart';
import '../../auth/application/auth_controller.dart';
import '../../lawyers/data/search_collections_repository.dart';
import '../../lawyers/domain/lawyer_models.dart';
import '../application/home_providers.dart';
import 'widgets/client_home_view.dart';
import 'widgets/home_header.dart';
import 'widgets/lawyer_home_view.dart';

/// Home tab inside the signed-in shell. Renders the client feed or the lawyer
/// workspace feed depending on the signed-in account role.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).session;
    if (session == null) return const SizedBox.shrink();

    final feedAsync = ref.watch(homeFeedProvider);
    final isLawyer = session.role.isLawyer;
    final recentChats = isLawyer
        ? const <SearchHistoryEntry>[]
        : (ref.watch(searchHistoryProvider).asData?.value ??
            const <SearchHistoryEntry>[]);

    return Scaffold(
      body: AppBackdrop(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              HomeHeader(session: session),
              Expanded(
                child: feedAsync.when(
                  loading: () =>
                      const AppLoader(message: 'Loading your home…'),
                  error: (_, _) => AppErrorState(
                    message: 'We could not load your home feed. '
                        'Check your connection and try again.',
                    onRetry: () => ref.invalidate(homeFeedProvider),
                  ),
                  data: (feed) => RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(homeFeedProvider);
                      try {
                        await ref.read(homeFeedProvider.future);
                      } catch (_) {
                        // The error state below handles failed refreshes.
                      }
                    },
                    child: isLawyer
                        ? LawyerHomeView(session: session, feed: feed)
                        : ClientHomeView(
                            session: session,
                            feed: feed,
                            recentChats: recentChats,
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
