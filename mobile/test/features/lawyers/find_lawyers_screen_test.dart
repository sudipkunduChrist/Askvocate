import 'package:askvocate/core/network/api_exception.dart';
import 'package:askvocate/core/theme/app_theme.dart';
import 'package:askvocate/features/lawyers/data/lawyer_discovery_repository.dart';
import 'package:askvocate/features/lawyers/data/search_collections_repository.dart';
import 'package:askvocate/features/lawyers/domain/lawyer_models.dart';
import 'package:askvocate/features/lawyers/presentation/find_lawyers_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class _FakeDiscovery implements LawyerDiscoveryRepository {
  _FakeDiscovery(this.responses);

  final List<Object> responses;
  final List<String> queries = [];

  @override
  Future<LawyerMatchResult> match(
    String query, {
    bool recordInSearchHistory = true,
  }) async {
    queries.add(query);
    final next = responses.removeAt(0);
    if (next is Exception) throw next;
    return next as LawyerMatchResult;
  }

  @override
  Future<LawyerProfile> fetchProfile(String recordId) async =>
      throw UnimplementedError();
}

const _lawyer = RecommendedLawyer(
  id: 'ADV-000001',
  name: 'Adv. Nidhi Bose',
  city: 'Raipur',
  primaryPractice: 'Property Law',
  secondaryPractice: 'Contract Law',
  experienceLevel: '18 years',
  yearsExperience: 18,
  rating: 4.4,
  consultationFee: 5000,
  matchType: 'primary',
);

const _success = LawyerMatchSuccess(
  query: 'My landlord won\'t return my deposit',
  detectedDomain: 'Property & Land',
  classificationReason: 'Matched to property practice.',
  lawyers: [_lawyer],
);

final _historyEntry = SearchHistoryEntry(
  id: 'h1',
  query: 'Tenant deposit dispute',
  detectedDomain: 'Property & Land',
  classificationReason: 'Matched to property practice.',
  needsClarification: false,
  clarificationQuestion: '',
  lawyers: const [
    LawyerSnapshot(
      lawyerId: 'ADV-000001',
      name: 'Adv. Nidhi Bose',
      specialty: 'Property Law',
      location: 'Raipur',
      rating: 4.4,
      yearsExperience: 18,
      consultationFee: 5000,
    ),
  ],
  createdAtMillis: DateTime.utc(2026, 12, 20, 10).millisecondsSinceEpoch,
);

Widget _app(
  _FakeDiscovery repository, {
  String? initialLocation,
  List<SearchHistoryEntry> history = const [],
}) {
  final router = GoRouter(
    initialLocation: initialLocation ?? '/home/find-lawyers',
    routes: [
      GoRoute(
        path: '/home/find-lawyers',
        builder: (_, state) => FindLawyersScreen(
          initialQuery: state.uri.queryParameters['q'],
          historyId: state.uri.queryParameters['historyId'],
        ),
        routes: [
          GoRoute(
            path: 'search-history',
            builder: (_, _) => const Scaffold(body: Text('Search History Page')),
          ),
        ],
      ),
      GoRoute(
        path: '/home/lawyers/:lawyerId',
        builder: (_, state) => Scaffold(
          body: Center(
            child: Text('Profile ${state.pathParameters['lawyerId']}'),
          ),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  return ProviderScope(
    overrides: [
      lawyerDiscoveryRepositoryProvider.overrideWithValue(repository),
      searchHistoryProvider.overrideWith((ref) async => history),
    ],
    child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
  );
}

void _useTallViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Finder _textFieldWithHint(String hint) => find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.decoration?.hintText == hint,
    );

void main() {
  testWidgets('Short descriptions are rejected before calling the AI service',
      (tester) async {
    _useTallViewport(tester);
    final repository = _FakeDiscovery([]);
    await tester.pumpWidget(_app(repository));

    expect(find.text('Describe your legal issue'), findsOneWidget);

    await tester.enterText(_textFieldWithHint('Describe your case...'), 'short');
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();

    expect(
      find.text('Please describe the legal issue in a little more detail.'),
      findsOneWidget,
    );
    expect(repository.queries, isEmpty);
  });

  testWidgets('Prefills the case description from the home search query',
      (tester) async {
    _useTallViewport(tester);
    await tester.pumpWidget(
      _app(
        _FakeDiscovery([]),
        initialLocation:
            '/home/find-lawyers?q=Tenant%20deposit%20dispute',
      ),
    );

    expect(find.text('Tenant deposit dispute'), findsOneWidget);
  });

  testWidgets('Shows matched advocates in the chat and opens their profile',
      (tester) async {
    _useTallViewport(tester);
    final repository = _FakeDiscovery([_success]);
    await tester.pumpWidget(_app(repository));

    await tester.enterText(
      _textFieldWithHint('Describe your case...'),
      'My landlord won\'t return my deposit',
    );
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();

    expect(repository.queries, ['My landlord won\'t return my deposit']);
    expect(find.textContaining('Matched area: Property & Land'), findsOneWidget);
    expect(find.text('1 matching advocate found'), findsOneWidget);
    expect(find.text('Adv. Nidhi Bose'), findsOneWidget);
    expect(find.text('Property Law'), findsOneWidget);
    expect(find.text('₹5000'), findsOneWidget);

    await tester.tap(find.text('Adv. Nidhi Bose'));
    await tester.pumpAndSettle();
    expect(find.text('Profile ADV-000001'), findsOneWidget);
  });

  testWidgets('Clarification round-trip appends the answer and re-matches',
      (tester) async {
    _useTallViewport(tester);
    final repository = _FakeDiscovery([
      const LawyerMatchClarification(
        query: 'My vehicle was seized by the finance company',
        question: 'Who seized the vehicle: police or a recovery agent?',
      ),
      const LawyerMatchSuccess(
        query: 'My vehicle was seized by the finance company\n'
            'Clarification: The police',
        detectedDomain: 'Traffic & Motor Vehicle Violations',
        classificationReason: '',
        lawyers: [_lawyer],
      ),
    ]);
    await tester.pumpWidget(_app(repository));

    const description = 'My vehicle was seized by the finance company';
    await tester.enterText(_textFieldWithHint('Describe your case...'), description);
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();

    expect(find.text('One more detail'), findsOneWidget);
    expect(
      find.text('Who seized the vehicle: police or a recovery agent?'),
      findsOneWidget,
    );

    // Empty answer is rejected locally.
    await tester.tap(find.text('Continue matching'));
    await tester.pumpAndSettle();
    expect(find.text('Please answer this question to continue'), findsOneWidget);
    expect(repository.queries, [description]);

    await tester.enterText(_textFieldWithHint('Your answer'), 'The police');
    await tester.tap(find.text('Continue matching'));
    await tester.pumpAndSettle();

    expect(repository.queries, [
      description,
      '$description\nClarification: The police',
    ]);
    expect(
      find.textContaining(
        'Matched area: Traffic & Motor Vehicle Violations',
      ),
      findsOneWidget,
    );
    expect(find.text('Adv. Nidhi Bose'), findsOneWidget);
  });

  testWidgets('Shows an error bubble and retries the failed request',
      (tester) async {
    _useTallViewport(tester);
    final repository = _FakeDiscovery([
      const ApiException(message: 'The AI matching service is unavailable.'),
      _success,
    ]);
    await tester.pumpWidget(_app(repository));

    await tester.enterText(
      _textFieldWithHint('Describe your case...'),
      'My landlord won\'t return my deposit',
    );
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();

    expect(
      find.text('The AI matching service is unavailable.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Adv. Nidhi Bose'), findsOneWidget);
    expect(repository.queries, hasLength(2));
  });

  testWidgets('Previous chats sheet lists stored chats and opens a session',
      (tester) async {
    _useTallViewport(tester);
    await tester.pumpWidget(
      _app(_FakeDiscovery([]), history: [_historyEntry]),
    );

    await tester.tap(find.byTooltip('Previous chats'));
    await tester.pumpAndSettle();

    expect(find.text('Previous chats'), findsOneWidget);
    expect(find.text('Tenant deposit dispute'), findsOneWidget);
    expect(find.textContaining('Property & Land'), findsOneWidget);

    await tester.tap(find.text('Tenant deposit dispute'));
    await tester.pumpAndSettle();

    expect(find.text('Adv. Nidhi Bose'), findsOneWidget);
    expect(find.textContaining('Matched area: Property & Land'), findsOneWidget);
  });

  testWidgets('New chat clears the current conversation', (tester) async {
    _useTallViewport(tester);
    await tester.pumpWidget(_app(_FakeDiscovery([_success])));

    await tester.enterText(
      _textFieldWithHint('Describe your case...'),
      'My landlord won\'t return my deposit',
    );
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Adv. Nidhi Bose'), findsOneWidget);

    await tester.tap(find.byTooltip('New chat'));
    await tester.pumpAndSettle();

    expect(find.text('Describe your legal issue'), findsOneWidget);
    expect(find.text('Adv. Nidhi Bose'), findsNothing);
  });

  testWidgets('Results render on a phone-width viewport without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(_FakeDiscovery([_success])));
    await tester.enterText(
      _textFieldWithHint('Describe your case...'),
      'My landlord won\'t return my deposit',
    );
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();

    await tester.dragUntilVisible(
      find.text('Adv. Nidhi Bose'),
      find.byType(Scrollable).first,
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    expect(find.text('Adv. Nidhi Bose'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
