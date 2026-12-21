import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/coming_soon.dart';
import '../../../auth/domain/auth_session.dart';
import '../../../lawyers/domain/lawyer_models.dart';
import '../../domain/home_models.dart';
import 'appointments_section.dart';
import 'assistant_promo_card.dart';
import 'home_hero_card.dart';
import 'home_search_bar.dart';
import 'insights_section.dart';
import 'legal_categories_section.dart';
import 'quick_actions_row.dart';
import 'recent_chats_section.dart';
import 'top_lawyers_section.dart';

/// Client Home feed: hero, search, quick actions, recent chats, upcoming
/// appointments, legal categories, top-rated lawyers, AI assistant promo and
/// legal insights.
class ClientHomeView extends StatefulWidget {
  const ClientHomeView({
    super.key,
    required this.session,
    required this.feed,
    this.recentChats = const [],
  });

  final AuthSession session;
  final HomeFeed feed;
  final List<SearchHistoryEntry> recentChats;

  @override
  State<ClientHomeView> createState() => _ClientHomeViewState();
}

class _ClientHomeViewState extends State<ClientHomeView> {
  late final ValueNotifier<String?> _selectedCategory;

  @override
  void initState() {
    super.initState();
    _selectedCategory = ValueNotifier(_defaultCategoryId());
  }

  @override
  void didUpdateWidget(covariant ClientHomeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.feed.categories != widget.feed.categories &&
        _selectedCategory.value == null) {
      _selectedCategory.value = _defaultCategoryId();
    }
  }

  @override
  void dispose() {
    _selectedCategory.dispose();
    super.dispose();
  }

  String? _defaultCategoryId() {
    for (final category in widget.feed.categories) {
      if (category.name.toLowerCase() == 'all') return category.id;
    }
    return widget.feed.categories.isEmpty ? null : widget.feed.categories.first.id;
  }

  List<FeaturedLawyer> _visibleLawyers(String? selectedId) {
    LegalCategory? selected;
    for (final category in widget.feed.categories) {
      if (category.id == selectedId) {
        selected = category;
        break;
      }
    }
    if (selected == null || selected.name.toLowerCase() == 'all') {
      return widget.feed.topLawyers;
    }
    final needle = selected.name.toLowerCase();
    return widget.feed.topLawyers
        .where((lawyer) => lawyer.specialty.toLowerCase().contains(needle))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final feed = widget.feed;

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
            onPrimaryAction: () => context.push(AppRoutes.findLawyers),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: HomeSearchBar(
            onSubmitted: (query) =>
                context.push(AppRoutes.findLawyersFor(query: query)),
            onFilterTap: () =>
                showComingSoon(context, 'Search filters are coming soon.'),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: QuickActionsRow(
            onFindAdvocate: () => context.push(AppRoutes.findLawyers),
            onAppointments: () => context.go(AppRoutes.cases),
          ),
        ),
        if (widget.recentChats.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xl),
          RecentChatsSection(
            chats: widget.recentChats,
            onChatTap: (chat) =>
                context.push(AppRoutes.findLawyersFor(historyId: chat.id)),
            onViewAll: () => context.push(AppRoutes.searchHistory),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        if (feed.upcomingAppointments.isNotEmpty) ...[
          AppointmentsSection(
            appointments: feed.upcomingAppointments,
            onAppointmentTap: (_) => context.go(AppRoutes.cases),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
        ValueListenableBuilder<String?>(
          valueListenable: _selectedCategory,
          builder: (context, selectedId, _) => LegalCategoriesSection(
            categories: feed.categories,
            selectedId: selectedId,
            onSelected: (id) => _selectedCategory.value = id,
            onViewAll: () => context.push(AppRoutes.findLawyers),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        ValueListenableBuilder<String?>(
          valueListenable: _selectedCategory,
          builder: (context, selectedId, _) => TopLawyersSection(
            lawyers: _visibleLawyers(selectedId),
            onViewAll: () => context.push(AppRoutes.findLawyers),
            onLawyerTap: (lawyer) => showComingSoon(
              context,
              'Start a new chat to view full advocate profiles.',
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: AssistantPromoCard(
            onTap: () => context.push(AppRoutes.assistant),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        InsightsSection(
          title: 'Legal Insights',
          items: feed.insights,
          onInsightTap: (item) =>
              showComingSoon(context, 'Article: ${item.title} — coming soon.'),
        ),
      ],
    );
  }
}
