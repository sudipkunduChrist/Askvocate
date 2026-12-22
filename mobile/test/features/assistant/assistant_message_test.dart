import 'package:askvocate/features/assistant/domain/assistant_models.dart';
import 'package:flutter_test/flutter_test.dart';

const _query = 'My landlord in Pune withheld my rental deposit.';

AssistantMessage _message({
  String id = 'reply',
  String recommendationQuery = _query,
  bool isUser = false,
  bool isMatching = false,
  AssistantMatchResult? matchingResult,
  String? matchingError,
}) {
  return AssistantMessage(
    id: id,
    text: 'Find lawyers in this chat.',
    timestamp: '9:15 PM',
    isUser: isUser,
    recommendationQuery: recommendationQuery,
    isMatching: isMatching,
    matchingResult: matchingResult,
    matchingError: matchingError,
  );
}

void main() {
  group('AssistantMessage.matchingQueryFor', () {
    test('uses the current case query for inline matching', () {
      expect(_message().matchingQueryFor(), _query);
    });

    test('loading and completed messages cannot submit duplicate requests', () {
      expect(_message(isMatching: true).matchingQueryFor(), isNull);
      expect(
        _message(
          matchingResult: const AssistantMatchSuccess(
            detectedDomain: 'Property & Land',
            lawyers: [],
          ),
        ).matchingQueryFor(),
        isNull,
      );
      expect(_message(isUser: true).matchingQueryFor(), isNull);
    });

    test('clarification preserves case and appends answer within limit', () {
      final clarification = _message(
        matchingResult: const AssistantMatchClarification(
          question: 'Who withheld it?',
          originalQuery: _query,
        ),
      );
      expect(
        clarification.matchingQueryFor(' My landlord '),
        '$_query\nClarification: My landlord',
      );
      expect(clarification.matchingQueryFor(' '), isNull);
      expect(_message().matchingQueryFor('My landlord'), isNull);

      final long = _message(
        matchingResult: AssistantMatchClarification(
          question: 'Where?',
          originalQuery: 'x' * 2000,
        ),
      );
      final expanded = long.matchingQueryFor('Pune')!;
      expect(expanded.length, 2000);
      expect(expanded.endsWith('\nClarification: Pune'), isTrue);
    });

    test('failed clarification request retries with expanded case', () {
      const expanded = '$_query\nClarification: Pune';
      final message = _message(
        recommendationQuery: expanded,
        matchingError: 'Timed out',
        matchingResult: const AssistantMatchClarification(
          question: 'Where?',
          originalQuery: _query,
        ),
      );
      expect(message.matchingQueryFor(), expanded);
    });
  });

  group('AssistantMessage serialization', () {
    test('round-trips legacy matching result shape', () {
      final original = _message(
        id: 'assistant-1',
        recommendationQuery: _query,
        matchingResult: const AssistantMatchSuccess(
          detectedDomain: 'Property & Land',
          lawyers: [
            AssistantLawyer(
              id: 'ADV-1',
              name: 'Adv. Nidhi Bose',
              specialty: 'Property Law',
              rating: 4.4,
              reviewCount: 12,
              location: 'Raipur',
              bio: 'Contract Law',
              yearsExperience: 18,
              isVerified: true,
              consultationFee: 5000,
            ),
          ],
        ),
      );

      final json = original.toJson();
      expect(json['role'], 'assistant');
      expect(json['content'], original.text);
      final match = json['matchingResult'] as Map<String, dynamic>;
      expect(match['type'], 'success');
      final lawyer =
          (match['lawyers'] as List<dynamic>).single as Map<String, dynamic>;
      expect(lawyer['name'], 'Adv. Nidhi Bose');
      expect(lawyer['specialty'], 'Property Law');
      expect(lawyer['location'], 'Raipur');
      expect(lawyer['isVerified'], isTrue);
      expect(lawyer['consultationFee'], 5000);

      final parsed = AssistantMessage.fromJson(json);
      expect(parsed.id, 'assistant-1');
      expect(parsed.isUser, isFalse);
      expect(parsed.recommendationQuery, _query);
      final result = parsed.matchingResult as AssistantMatchSuccess;
      expect(result.detectedDomain, 'Property & Land');
      expect(result.lawyers.single.name, 'Adv. Nidhi Bose');
      expect(result.lawyers.single.yearsExperience, 18);
      expect(result.lawyers.single.rating, 4.4);
    });

    test('round-trips clarification and error fields', () {
      final message = _message(
        matchingResult: const AssistantMatchClarification(
          question: 'Which city?',
          originalQuery: _query,
        ),
        matchingError: 'Retry matching',
      );
      final json = message.toJson();
      final parsed = AssistantMessage.fromJson(json);
      expect(parsed.matchingError, 'Retry matching');
      final result = parsed.matchingResult as AssistantMatchClarification;
      expect(result.question, 'Which city?');
      expect(result.originalQuery, _query);
    });

    test('welcome message uses the legacy welcome id and text', () {
      final welcome = assistantWelcomeMessage(now: DateTime(2026, 1, 1, 21, 5));
      expect(welcome.id, AssistantMessage.welcomeId);
      expect(welcome.isWelcome, isTrue);
      expect(welcome.isUser, isFalse);
      expect(welcome.text, contains('Tell me what happened in your own words'));
      expect(welcome.timestamp, '9:05 PM');
    });
  });

  group('AssistantReply.fromJson', () {
    test('parses status, actions and defaults', () {
      final reply = AssistantReply.fromJson({
        'status': 'ready',
        'reply': 'Keep the notice.',
        'follow_up_question': '',
        'case_summary': 'Notice dispute.',
        'lawyer_matching_requested': true,
        'recommendation_query': 'Notice dispute in Pune.',
        'suggested_actions': ['Photograph it', '  ', 42],
        'disclaimer': 'not legal advice',
        'provider': 'nvidia:test',
      });
      expect(reply.status, 'ready');
      expect(reply.lawyerMatchingRequested, isTrue);
      expect(reply.recommendationQuery, 'Notice dispute in Pune.');
      expect(reply.suggestedActions, ['Photograph it', '42']);
      expect(reply.provider, 'nvidia:test');

      final fallback = AssistantReply.fromJson({
        'status': 'unknown',
        'reply': 'Hello',
      });
      expect(fallback.status, 'gathering');
      expect(fallback.suggestedActions, isEmpty);
    });

    test('rejects missing or empty reply', () {
      expect(
        () => AssistantReply.fromJson({'reply': '   '}),
        throwsFormatException,
      );
    });
  });
}
