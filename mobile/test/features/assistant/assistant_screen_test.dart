import 'package:askvocate/core/network/api_exception.dart';
import 'package:askvocate/core/theme/app_theme.dart';
import 'package:askvocate/features/assistant/data/active_chat_store.dart';
import 'package:askvocate/features/assistant/data/legal_assistant_repository.dart';
import 'package:askvocate/features/assistant/data/saved_ai_chat_repository.dart';
import 'package:askvocate/features/assistant/domain/assistant_models.dart';
import 'package:askvocate/features/assistant/presentation/assistant_history_screen.dart';
import 'package:askvocate/features/assistant/presentation/assistant_screen.dart';
import 'package:askvocate/features/auth/application/auth_controller.dart';
import 'package:askvocate/features/auth/domain/auth_session.dart';
import 'package:askvocate/features/auth/domain/user_role.dart';
import 'package:askvocate/features/lawyers/data/lawyer_discovery_repository.dart';
import 'package:askvocate/features/lawyers/domain/lawyer_models.dart';
import 'package:askvocate/features/lawyers/presentation/lawyer_profile_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class _FakeAssistantRepository implements LegalAssistantRepository {
  final List<Object> responses = [];
  final List<List<AssistantTurn>> requests = [];

  @override
  Future<AssistantReply> send(List<AssistantTurn> turns) async {
    requests.add(List.of(turns));
    if (responses.isEmpty) {
      throw StateError('No fake AI response configured');
    }
    final next = responses.removeAt(0);
    if (next is Exception) throw next;
    return next as AssistantReply;
  }
}

class _FakeDiscovery implements LawyerDiscoveryRepository {
  final List<Object> responses = [];
  final List<String> queries = [];
  LawyerProfile? profile;

  @override
  Future<LawyerMatchResult> match(
    String query, {
    bool recordInSearchHistory = true,
  }) async {
    queries.add(query);
    if (responses.isEmpty) {
      throw StateError('No fake matching response configured');
    }
    final next = responses.removeAt(0);
    if (next is Exception) throw next;
    return next as LawyerMatchResult;
  }

  @override
  Future<LawyerProfile> fetchProfile(String recordId) async {
    final current = profile;
    if (current == null) throw StateError('No fake profile configured');
    return current;
  }
}

class _FakeSavedChats implements SavedAiChatRepository {
  final Map<String, List<AssistantMessage>> chats = {};
  final List<AssistantChatSummary> summaries = [];
  final List<String> deleted = [];
  final List<({String? chatId, List<AssistantMessage> messages})> saveCalls =
      [];
  int _nextId = 1;

  @override
  Future<List<AssistantChatSummary>> listChats() async => List.of(summaries);

  @override
  Future<List<AssistantMessage>> loadChat(String chatId) async {
    final messages = chats[chatId];
    if (messages == null) {
      throw const ApiException(
        message: 'The requested item was not found.',
        statusCode: 404,
      );
    }
    return List.of(messages);
  }

  @override
  Future<String> saveChat(
    String? chatId,
    List<AssistantMessage> messages,
  ) async {
    saveCalls.add((chatId: chatId, messages: List.of(messages)));
    final id = chatId ?? 'chat-${_nextId++}';
    chats[id] = List.of(messages);
    final last = messages.last.text;
    final title = last.length > 60 ? last.substring(0, 60) : last;
    summaries.removeWhere((item) => item.id == id);
    summaries.insert(
      0,
      AssistantChatSummary(
        id: id,
        title: title,
        updatedAtMillis: DateTime.utc(2026, 12, 21, 10).millisecondsSinceEpoch,
        messageCount: messages.length,
      ),
    );
    return id;
  }

  @override
  Future<void> deleteChat(String chatId) async {
    deleted.add(chatId);
    chats.remove(chatId);
    summaries.removeWhere((item) => item.id == chatId);
  }
}

class _AuthenticatedAuthController extends AuthController {
  @override
  AuthState build() => const AuthState.authenticated(_client);
}

const _client = AuthSession(
  userId: 'c1',
  name: 'Asha Verma',
  email: 'asha@example.com',
  role: UserRole.client,
);

const _userText = 'My landlord withheld my rental deposit in Pune.';
const _caseQuery = 'Rental deposit dispute in Pune.';

const _recommendedLawyer = RecommendedLawyer(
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

const _profile = LawyerProfile(
  recordId: 'ADV-000001',
  name: 'Adv. Nidhi Bose',
  gender: 'Female',
  designation: 'Advocate / Senior Practitioner',
  barCouncil: 'Bar Council of Chhattisgarh',
  enrollmentNumber: 'CG/30659/2006',
  enrollmentDate: '20-08-2006',
  advocateStatus: 'Practising',
  yearsExperience: 18,
  state: 'Chhattisgarh',
  district: 'Raipur',
  city: 'Raipur',
  pincode: '728104',
  primaryCourt: 'Chhattisgarh High Court',
  otherCourts: 'District Court, Raipur',
  primaryPracticeArea: 'Property Law',
  secondaryPracticeAreas: 'Contract Law',
  practiceType: 'Chambers',
  firm: 'Test Chambers',
  barMembership: 'State Bar Council Member',
  lawDegree: 'B.A. LL.B.',
  lawSchool: 'Test University',
  languages: 'English',
  consultationMode: 'Online',
  availability: 'Available',
  email: 'nidhi.bose@example.com',
  phone: '-9639333495',
  officeAddress: 'Raipur',
  rating: 4.4,
  consultationFee: 5000,
  casesHandled: 100,
  verificationStatus: 'Verified',
  experienceLevel: '18 years',
);

AssistantReply _reply({
  String status = 'ready',
  String reply = 'Keep your rent agreement and payment proof.',
  String followUp = '',
  String summary = _caseQuery,
  bool requested = false,
  String query = '',
  List<String> actions = const [],
}) {
  return AssistantReply(
    status: status,
    reply: reply,
    followUpQuestion: followUp,
    caseSummary: summary,
    lawyerMatchingRequested: requested,
    recommendationQuery: query,
    suggestedActions: actions,
    disclaimer: '',
    provider: 'test',
  );
}

AssistantMessage _assistantMessage(
  String id,
  String text, {
  String recommendationQuery = '',
}) {
  return AssistantMessage(
    id: id,
    text: text,
    timestamp: '9:15 PM',
    isUser: false,
    recommendationQuery: recommendationQuery,
  );
}

class _Harness {
  _Harness({String initialLocation = '/assistant'}) {
    router = GoRouter(
      initialLocation: initialLocation,
      routes: [
        GoRoute(
          path: '/home',
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('Shell Home'))),
        ),
        GoRoute(
          path: '/assistant',
          builder: (_, _) => const AssistantScreen(),
          routes: [
            GoRoute(
              path: 'history',
              builder: (_, _) => const AssistantHistoryScreen(),
            ),
            GoRoute(
              path: 'lawyers/:lawyerId',
              builder: (_, state) => LawyerProfileScreen(
                lawyerId: state.pathParameters['lawyerId']!,
              ),
            ),
          ],
        ),
      ],
    );
  }

  final ai = _FakeAssistantRepository();
  final discovery = _FakeDiscovery();
  final saved = _FakeSavedChats();
  final active = InMemoryActiveAssistantChatStore();
  late final GoRouter router;

  Widget build() {
    return ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(_AuthenticatedAuthController.new),
        legalAssistantRepositoryProvider.overrideWithValue(ai),
        lawyerDiscoveryRepositoryProvider.overrideWithValue(discovery),
        savedAiChatRepositoryProvider.overrideWithValue(saved),
        activeAssistantChatStoreProvider.overrideWithValue(active),
      ],
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    );
  }
}

void _useTallViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Finder _textFieldWithHint(String hint) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.hintText == hint,
);

void _seedChat(
  _FakeSavedChats saved, {
  required String id,
  required String title,
  required String userText,
  required String assistantText,
}) {
  saved.chats[id] = [
    assistantWelcomeMessage(),
    AssistantMessage(
      id: '$id-user',
      text: userText,
      timestamp: '9:16 PM',
      isUser: true,
    ),
    _assistantMessage('$id-assistant', assistantText),
  ];
  saved.summaries.add(
    AssistantChatSummary(
      id: id,
      title: title,
      updatedAtMillis: DateTime.utc(2026, 12, 20, 10).millisecondsSinceEpoch,
      messageCount: 3,
    ),
  );
}

void main() {
  testWidgets('Shows welcome and notice, validates input and sends a message', (
    tester,
  ) async {
    _useTallViewport(tester);
    final h = _Harness();
    h.ai.responses.add(
      _reply(
        reply: 'Keep the agreement.\n\nThis is not legal advice.',
        followUp: 'When did you vacate?',
        actions: const ['Collect receipts'],
      ),
    );

    await tester.pumpWidget(h.build());
    await tester.pumpAndSettle();

    expect(find.text('Legal Assistant'), findsOneWidget);
    expect(find.text('Preliminary legal information'), findsOneWidget);
    expect(
      find.textContaining('General legal information only'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Tell me what happened in your own words'),
      findsOneWidget,
    );

    await tester.enterText(_textFieldWithHint('Describe what happened…'), 'hi');
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter at least 3 characters.'), findsOneWidget);
    expect(h.ai.requests, isEmpty);

    await tester.enterText(
      _textFieldWithHint('Describe what happened…'),
      _userText,
    );
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();

    expect(h.ai.requests.single.single.content, _userText);
    expect(find.text(_userText), findsOneWidget);
    expect(
      find.text(
        'Keep the agreement.\n\nWhen did you vacate?'
        '\n\nSuggested next steps:\n• Collect receipts',
      ),
      findsOneWidget,
    );
    expect(h.saved.chats['chat-1']!.length, 3);
    expect(await h.active.read('c1'), 'chat-1');
  });

  testWidgets('Inline matching clarifies and opens a matched lawyer profile', (
    tester,
  ) async {
    _useTallViewport(tester);
    final h = _Harness();
    h.discovery.profile = _profile;
    h.ai.responses.add(
      _reply(
        status: 'gathering',
        reply: 'Tap Find matching lawyers to see advocates in this chat.',
        summary: '',
        requested: true,
        query: _caseQuery,
      ),
    );
    h.discovery.responses.add(
      const LawyerMatchClarification(
        query: _caseQuery,
        question: 'Which city?',
      ),
    );
    h.discovery.responses.add(
      const LawyerMatchSuccess(
        query: '$_caseQuery\nClarification: Pune',
        detectedDomain: 'Property & Land',
        classificationReason: 'Matched.',
        lawyers: [_recommendedLawyer],
      ),
    );

    await tester.pumpWidget(h.build());
    await tester.pumpAndSettle();
    await tester.enterText(
      _textFieldWithHint('Describe what happened…'),
      _userText,
    );
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();

    final findLawyers = find.text('Find matching lawyers');
    expect(findLawyers, findsOneWidget);
    await tester.ensureVisible(findLawyers);
    await tester.tap(findLawyers);
    await tester.pumpAndSettle();

    expect(h.discovery.queries, [_caseQuery]);
    expect(find.text('Which city?'), findsOneWidget);

    await tester.tap(find.text('Continue matching'));
    await tester.pumpAndSettle();
    expect(
      find.text('Please answer this question to continue'),
      findsOneWidget,
    );
    expect(h.discovery.queries, [_caseQuery]);

    await tester.enterText(_textFieldWithHint('Your answer'), 'Pune');
    await tester.tap(find.text('Continue matching'));
    await tester.pumpAndSettle();

    expect(h.discovery.queries, [
      _caseQuery,
      '$_caseQuery\nClarification: Pune',
    ]);
    expect(find.text('1 matching lawyer found'), findsOneWidget);
    expect(find.text('Property & Land'), findsOneWidget);
    expect(find.text('Adv. Nidhi Bose'), findsOneWidget);
    expect(find.text('Property Law'), findsOneWidget);
    expect(find.text('₹5000'), findsOneWidget);

    await tester.tap(find.text('Adv. Nidhi Bose'));
    await tester.pumpAndSettle();
    expect(find.text('CG/30659/2006'), findsOneWidget);
    expect(find.text('Adv. Nidhi Bose'), findsWidgets);
  });

  testWidgets('Retry response completes a timed-out reply without duplicates', (
    tester,
  ) async {
    _useTallViewport(tester);
    final h = _Harness();
    h.ai.responses.add(
      const ApiException(
        message: 'The request timed out.',
        type: ApiErrorType.timeout,
      ),
    );

    await tester.pumpWidget(h.build());
    await tester.pumpAndSettle();
    await tester.enterText(
      _textFieldWithHint('Describe what happened…'),
      _userText,
    );
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'The legal assistant took too long to respond. Your conversation '
        'is still available. Please retry.',
      ),
      findsOneWidget,
    );
    expect(find.text('Retry response'), findsOneWidget);
    expect(find.text(_userText), findsOneWidget);

    h.ai.responses.add(_reply(reply: 'Keep the agreement.'));
    await tester.tap(find.text('Retry response'));
    await tester.pumpAndSettle();

    expect(find.text('Retry response'), findsNothing);
    expect(find.text('Keep the agreement.'), findsOneWidget);
    expect(find.text(_userText), findsOneWidget);
    expect(h.ai.requests.length, 2);
  });

  testWidgets('Remembers and restores the active saved chat on open', (
    tester,
  ) async {
    _useTallViewport(tester);
    final h = _Harness();
    _seedChat(
      h.saved,
      id: 'c1',
      title: 'Stored chat',
      userText: _userText,
      assistantText: 'Stored advice.',
    );
    await h.active.write('c1', 'c1');

    await tester.pumpWidget(h.build());
    await tester.pumpAndSettle();

    expect(find.text('Stored advice.'), findsOneWidget);
    expect(find.text(_userText), findsOneWidget);
    expect(h.ai.requests, isEmpty);
  });

  testWidgets('History lists, opens, deletes chats and starts a new chat', (
    tester,
  ) async {
    _useTallViewport(tester);
    final h = _Harness();
    _seedChat(
      h.saved,
      id: 'c1',
      title: 'First stored chat',
      userText: 'First question text',
      assistantText: 'First stored reply',
    );
    _seedChat(
      h.saved,
      id: 'c2',
      title: 'Second stored chat',
      userText: 'Second question text',
      assistantText: 'Second stored reply',
    );

    await tester.pumpWidget(h.build());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Chat history'));
    await tester.pumpAndSettle();

    expect(find.text('AI Chat History'), findsOneWidget);
    expect(find.text('First stored chat'), findsOneWidget);
    expect(find.text('Second stored chat'), findsOneWidget);
    expect(find.textContaining('3 messages'), findsNWidgets(2));

    await tester.tap(find.text('Second stored chat'));
    await tester.pumpAndSettle();
    expect(find.text('Second stored reply'), findsOneWidget);
    expect(await h.active.read('c1'), 'c2');

    await tester.tap(find.byTooltip('Chat history'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete chat').first);
    await tester.pumpAndSettle();

    expect(h.saved.deleted, ['c1']);
    expect(find.text('First stored chat'), findsNothing);
    expect(find.text('Second stored chat'), findsOneWidget);
    expect(find.text('Chat deleted'), findsOneWidget);

    await tester.tap(find.byTooltip('New chat'));
    await tester.pumpAndSettle();

    expect(find.text('Second stored reply'), findsNothing);
    expect(
      find.textContaining('Tell me what happened in your own words'),
      findsOneWidget,
    );
    expect(await h.active.read('c1'), isNull);
  });

  testWidgets('Empty history explains how chats appear', (tester) async {
    _useTallViewport(tester);
    final h = _Harness();

    await tester.pumpWidget(h.build());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Chat history'));
    await tester.pumpAndSettle();

    expect(find.text('No saved chats yet'), findsOneWidget);
    expect(
      find.textContaining('Start a conversation with the Legal Assistant'),
      findsOneWidget,
    );
  });

  testWidgets('Back dismisses the keyboard before leaving the chat', (
    tester,
  ) async {
    _useTallViewport(tester);
    final h = _Harness();

    await tester.pumpWidget(h.build());
    await tester.pumpAndSettle();

    final field = _textFieldWithHint('Describe what happened…');
    await tester.tap(field);
    await tester.pumpAndSettle();
    final focusNode = tester.widget<TextField>(field).focusNode!;
    expect(focusNode.hasFocus, isTrue);

    // First Back only drops the keyboard; the chat stays open.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Legal Assistant'), findsOneWidget);
    expect(focusNode.hasFocus, isFalse);

    // Second Back leaves the Legal Assistant.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Shell Home'), findsOneWidget);
  });

  testWidgets('System back dismisses the keyboard before popping the route', (
    tester,
  ) async {
    _useTallViewport(tester);
    final h = _Harness(initialLocation: '/home');

    await tester.pumpWidget(h.build());
    await tester.pumpAndSettle();
    h.router.push('/assistant');
    await tester.pumpAndSettle();
    expect(find.text('Legal Assistant'), findsOneWidget);

    final field = _textFieldWithHint('Describe what happened…');
    await tester.tap(field);
    await tester.pumpAndSettle();
    final focusNode = tester.widget<TextField>(field).focusNode!;
    expect(focusNode.hasFocus, isTrue);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Legal Assistant'), findsOneWidget);
    expect(focusNode.hasFocus, isFalse);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Shell Home'), findsOneWidget);
  });

  testWidgets('Tapping the composer scrolls to the newest chat message', (
    tester,
  ) async {
    _useTallViewport(tester);
    final h = _Harness();
    final messages = <AssistantMessage>[assistantWelcomeMessage()];
    for (var i = 0; i < 30; i++) {
      messages.add(
        AssistantMessage(
          id: 'long-$i',
          text: i == 29
              ? 'Newest saved message'
              : 'Saved message $i ${'Case detail line. ' * 8}',
          timestamp: '9:15 PM',
          isUser: i.isEven,
        ),
      );
    }
    h.saved.chats['long'] = messages;
    h.saved.summaries.add(
      AssistantChatSummary(
        id: 'long',
        title: 'Long chat',
        updatedAtMillis: DateTime.utc(2026, 12, 20, 10).millisecondsSinceEpoch,
        messageCount: messages.length,
      ),
    );
    await h.active.write('c1', 'long');

    await tester.pumpWidget(h.build());
    await tester.pumpAndSettle();

    final controller = tester
        .widget<ListView>(find.byType(ListView))
        .controller!;
    expect(find.text('Newest saved message'), findsOneWidget);

    controller.jumpTo(0);
    await tester.pumpAndSettle();
    expect(find.text('Newest saved message'), findsNothing);

    await tester.tap(_textFieldWithHint('Describe what happened…'));
    await tester.pumpAndSettle();

    expect(find.text('Newest saved message'), findsOneWidget);
    expect(controller.offset, closeTo(controller.position.maxScrollExtent, 1));
  });

  testWidgets(
    'Left-edge swipe dismisses the keyboard instead of leaving chat',
    (tester) async {
      _useTallViewport(tester);
      final h = _Harness(initialLocation: '/home');

      await tester.pumpWidget(h.build());
      await tester.pumpAndSettle();
      h.router.push('/assistant');
      await tester.pumpAndSettle();

      final field = _textFieldWithHint('Describe what happened…');
      await tester.tap(field);
      await tester.pumpAndSettle();
      final focusNode = tester.widget<TextField>(field).focusNode!;
      expect(focusNode.hasFocus, isTrue);

      final swipe = await tester.startGesture(const Offset(10, 1200));
      await swipe.moveBy(const Offset(80, 0));
      await swipe.up();
      await tester.pumpAndSettle();

      expect(find.text('Legal Assistant'), findsOneWidget);
      expect(focusNode.hasFocus, isFalse);
    },
  );
}
