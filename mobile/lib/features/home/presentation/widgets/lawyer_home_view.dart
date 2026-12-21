import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/coming_soon.dart';
import '../../../../core/widgets/app_section_header.dart';
import '../../../auth/domain/auth_session.dart';
import '../../domain/home_models.dart';
import 'home_hero_card.dart';
import 'insights_section.dart';
import 'lawyer_workspace_grid.dart';

/// Lawyer Home feed: hero, "Your workspace" action grid and insights.
class LawyerHomeView extends StatefulWidget {
  const LawyerHomeView({super.key, required this.session, required this.feed});

  final AuthSession session;
  final HomeFeed feed;

  @override
  State<LawyerHomeView> createState() => _LawyerHomeViewState();
}

class _LawyerHomeViewState extends State<LawyerHomeView> {
  final _insightsKey = GlobalKey();

  void _scrollToInsights() {
    final target = _insightsKey.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      alignment: 0.05,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(
        top: AppSpacing.sm,
        bottom: AppSpacing.xxl,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: HomeHeroCard(
            session: widget.session,
            onPrimaryAction: () => context.go(AppRoutes.cases),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: AppSectionHeader(
            title: 'Your workspace',
            subtitle: 'The essentials for your day',
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: LawyerWorkspaceGrid(
            onAppointments: () => context.go(AppRoutes.cases),
            onMessages: () => context.go(AppRoutes.messages),
            onProfile: () => context.go(AppRoutes.profile),
            onInsights: _scrollToInsights,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        KeyedSubtree(
          key: _insightsKey,
          child: InsightsSection(
            title: 'Ideas and insights',
            items: widget.feed.insights,
            onInsightTap: (item) =>
                showComingSoon(context, 'Article: ${item.title} — coming soon.'),
          ),
        ),
      ],
    );
  }
}
