import 'package:askvocate/core/network/api_exception.dart';
import 'package:askvocate/features/lawyers/application/find_lawyers_controller.dart';
import 'package:askvocate/features/lawyers/data/lawyer_discovery_repository.dart';
import 'package:askvocate/features/lawyers/domain/lawyer_models.dart';
import 'package:flutter_test/flutter_test.dart';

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

const _success = LawyerMatchSuccess(
  query: 'Vehicle seizure clarification',
  detectedDomain: 'Banking & Finance',
  classificationReason: '',
  lawyers: [],
);

void main() {
  test('rejects short and over-limit descriptions locally', () async {
    final repository = _FakeDiscovery([]);
    final controller = FindLawyersController(repository: repository);
    addTearDown(controller.dispose);

    await controller.search('short');
    expect(
      controller.state.inputError,
      'Please describe the legal issue in a little more detail.',
    );
    expect(controller.state.items, isEmpty);

    await controller.search('a' * 2001);
    expect(
      controller.state.inputError,
      'Please keep the case description under 2000 characters.',
    );
    expect(repository.queries, isEmpty);
  });

  test('keeps a clarification round-trip within the AI query limit', () async {
    final repository = _FakeDiscovery([
      const LawyerMatchClarification(
        query: 'Vehicle seizure clarification',
        question: 'Who seized the vehicle?',
      ),
      _success,
    ]);
    final controller = FindLawyersController(repository: repository);
    addTearDown(controller.dispose);

    final longDescription = 'a' * 1900;
    await controller.search(longDescription);
    expect(repository.queries.single.length, 1900);
    expect(controller.state.clarificationQuestion, 'Who seized the vehicle?');

    await controller.submitClarification('The police${'b' * 600}');

    expect(repository.queries.length, 2);
    expect(repository.queries.last.length, lessThanOrEqualTo(2000));
    expect(repository.queries.last, contains('\nClarification: The police'));
    expect(controller.state.clarificationQuestion, isNull);
    expect(controller.state.items.last, isA<AssistantResultItem>());
  });

  test('shows an error bubble and retries without duplicating the query',
      () async {
    final repository = _FakeDiscovery([
      const ApiException(message: 'The AI matching service is unavailable.'),
      _success,
    ]);
    final controller = FindLawyersController(repository: repository);
    addTearDown(controller.dispose);

    await controller.search('My landlord kept my deposit');
    expect(controller.state.items.whereType<UserChatItem>(), hasLength(1));
    expect(controller.state.items.last, isA<AssistantErrorItem>());

    await controller.retry();
    expect(repository.queries, [
      'My landlord kept my deposit',
      'My landlord kept my deposit',
    ]);
    expect(controller.state.items.whereType<UserChatItem>(), hasLength(1));
    expect(controller.state.items.last, isA<AssistantResultItem>());
  });

  test('restores a stored successful session with its matched advocates', () {
    final controller = FindLawyersController(repository: _FakeDiscovery([]));
    addTearDown(controller.dispose);

    controller.restoreSession(
      SearchHistoryEntry(
        id: 'h1',
        query: 'My landlord kept my deposit\nClarification: The landlord',
        detectedDomain: 'Property & Land',
        classificationReason: 'Matched.',
        needsClarification: false,
        clarificationQuestion: '',
        lawyers: const [
          LawyerSnapshot(
            lawyerId: 'ADV-1',
            name: 'Adv. Nidhi Bose',
            specialty: 'Property Law',
            location: 'Raipur',
            rating: 4.4,
            yearsExperience: 18,
            consultationFee: 5000,
          ),
        ],
        createdAtMillis: 0,
      ),
    );

    final items = controller.state.items;
    expect(items.whereType<UserChatItem>(), hasLength(2));
    final result = items.last as AssistantResultItem;
    expect(result.result.detectedDomain, 'Property & Land');
    expect(result.result.lawyers.single.id, 'ADV-1');
    expect(result.result.lawyers.single.city, 'Raipur');
    expect(controller.state.clarificationQuestion, isNull);
  });

  test('restores a stored clarification session as still answerable', () {
    final controller = FindLawyersController(repository: _FakeDiscovery([]));
    addTearDown(controller.dispose);

    controller.restoreSession(
      SearchHistoryEntry(
        id: 'h2',
        query: 'My bike was seized',
        detectedDomain: 'Needs clarification',
        classificationReason: '',
        needsClarification: true,
        clarificationQuestion: 'Who seized the vehicle?',
        lawyers: const [],
        createdAtMillis: 0,
      ),
    );

    expect(controller.state.items.last, isA<AssistantClarificationItem>());
    expect(controller.state.clarificationQuestion, 'Who seized the vehicle?');
    expect(controller.state.baseQuery, 'My bike was seized');
  });
}
