import 'package:askvocate/core/theme/app_theme.dart';
import 'package:askvocate/features/lawyers/data/search_collections_repository.dart';
import 'package:askvocate/features/lawyers/domain/lawyer_models.dart';
import 'package:askvocate/features/lawyers/presentation/saved_advocates_screen.dart';
import 'package:askvocate/features/lawyers/presentation/search_history_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class _FakeCollections implements SearchCollectionsRepository {
  final List<String> deletedHistoryIds = [];
  final List<String> savedHistoryIds = [];
  final List<String> deletedSavedIds = [];

  @override
  Future<List<SearchHistoryEntry>> listHistory() async => const [];

  @override
  Future<void> deleteHistory(String id) async => deletedHistoryIds.add(id);

  @override
  Future<void> saveSearch(String historyId) async =>
      savedHistoryIds.add(historyId);

  @override
  Future<List<SavedSearch>> listSaved() async => const [];

  @override
  Future<void> deleteSaved(String id) async => deletedSavedIds.add(id);
}

const _snapshot = LawyerSnapshot(
  lawyerId: 'ADV-000001',
  name: 'Adv. Nidhi Bose',
  specialty: 'Property Law',
  location: 'Raipur',
  rating: 4.4,
  yearsExperience: 18,
  consultationFee: 5000,
);

final _historyEntry = SearchHistoryEntry(
  id: 'h1',
  query: 'My landlord won\'t return my deposit',
  detectedDomain: 'Property & Land',
  classificationReason: 'Matched to property.',
  needsClarification: false,
  clarificationQuestion: '',
  lawyers: const [_snapshot],
  createdAtMillis: DateTime.utc(2026, 12, 20, 10).millisecondsSinceEpoch,
);

final _savedSearch = SavedSearch(
  id: 's1',
  historyId: 'h1',
  name: 'Tenant deposit',
  query: 'My landlord won\'t return my deposit',
  detectedDomain: 'Property & Land',
  lawyers: const [_snapshot],
  createdAtMillis: DateTime.utc(2026, 12, 20, 10).millisecondsSinceEpoch,
);

Widget _app(
  _FakeCollections repository, {
  required Widget screen,
  List<SearchHistoryEntry> history = const [],
  List<SavedSearch> saved = const [],
}) {
  return ProviderScope(
    overrides: [
      searchCollectionsRepositoryProvider.overrideWithValue(repository),
      searchHistoryProvider.overrideWith((ref) async => history),
      savedSearchesProvider.overrideWith((ref) async => saved),
    ],
    child: MaterialApp(theme: AppTheme.light, home: screen),
  );
}

void main() {
  testWidgets('Search history lists entries and supports save and delete',
      (tester) async {
    final repository = _FakeCollections();
    await tester.pumpWidget(
      _app(
        repository,
        screen: const SearchHistoryScreen(),
        history: [_historyEntry],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('My landlord won\'t return my deposit'), findsOneWidget);
    expect(find.text('Property & Land'), findsOneWidget);
    expect(find.text('Adv. Nidhi Bose'), findsOneWidget);
    expect(find.text('20 Dec 2026'), findsOneWidget);

    await tester.tap(find.byTooltip('Save search'));
    await tester.pumpAndSettle();
    expect(repository.savedHistoryIds, ['h1']);
    expect(find.text('Saved to Saved Advocates'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete search'));
    await tester.pumpAndSettle();
    expect(repository.deletedHistoryIds, ['h1']);
  });

  testWidgets('Saved advocates lists saved groups and deletes them',
      (tester) async {
    final repository = _FakeCollections();
    await tester.pumpWidget(
      _app(
        repository,
        screen: const SavedAdvocatesScreen(),
        saved: [_savedSearch],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('My landlord won\'t return my deposit'), findsOneWidget);
    expect(find.textContaining('Adv. Nidhi Bose'), findsOneWidget);
    expect(find.text('Property Law • Raipur'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove saved search'));
    await tester.pumpAndSettle();
    expect(repository.deletedSavedIds, ['s1']);
  });

  testWidgets('Tapping a history card reopens that chat session',
      (tester) async {
    final repository = _FakeCollections();
    final router = GoRouter(
      initialLocation: '/home/search-history',
      routes: [
        GoRoute(
          path: '/home/search-history',
          builder: (_, _) => const SearchHistoryScreen(),
        ),
        GoRoute(
          path: '/home/find-lawyers',
          builder: (_, state) => Scaffold(
            body: Text('Chat ${state.uri.queryParameters['historyId']}'),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          searchCollectionsRepositoryProvider.overrideWithValue(repository),
          searchHistoryProvider.overrideWith((ref) async => [_historyEntry]),
          savedSearchesProvider.overrideWith((ref) async => const []),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('My landlord won\'t return my deposit'));
    await tester.pumpAndSettle();

    expect(find.text('Chat h1'), findsOneWidget);
  });

  testWidgets('Long domain badges fit narrow phones without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final longDomainHistory = SearchHistoryEntry(
      id: 'h2',
      query: 'Traffic challan issued for wrong parking',
      detectedDomain: 'Traffic & Motor Vehicle Violations',
      classificationReason: '',
      needsClarification: false,
      clarificationQuestion: '',
      lawyers: const [_snapshot],
      createdAtMillis: DateTime.utc(2026, 12, 20, 10).millisecondsSinceEpoch,
    );
    final longDomainSaved = SavedSearch(
      id: 's2',
      historyId: 'h2',
      name: 'Challan',
      query: 'Traffic challan issued for wrong parking',
      detectedDomain: 'Traffic & Motor Vehicle Violations',
      lawyers: const [_snapshot],
      createdAtMillis: DateTime.utc(2026, 12, 20, 10).millisecondsSinceEpoch,
    );
    final repository = _FakeCollections();

    await tester.pumpWidget(
      _app(
        repository,
        screen: const SearchHistoryScreen(),
        history: [longDomainHistory],
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      _app(
        repository,
        screen: const SavedAdvocatesScreen(),
        saved: [longDomainSaved],
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Empty states explain the next step', (tester) async {
    final repository = _FakeCollections();
    await tester.pumpWidget(
      _app(repository, screen: const SavedAdvocatesScreen()),
    );
    await tester.pumpAndSettle();
    expect(find.text('No saved advocates yet'), findsOneWidget);

    await tester.pumpWidget(
      _app(repository, screen: const SearchHistoryScreen()),
    );
    await tester.pumpAndSettle();
    expect(find.text('No search history yet'), findsOneWidget);
  });
}
