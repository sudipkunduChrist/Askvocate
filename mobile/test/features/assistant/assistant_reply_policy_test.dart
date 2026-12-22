import 'package:askvocate/features/assistant/domain/assistant_models.dart';
import 'package:askvocate/features/assistant/domain/assistant_reply_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const caseContext = 'My university withheld my original documents in Delhi.';

  String query({
    String reply = 'I can help.',
    String latest = 'What should I do?',
    String providedQuery = '',
    String summary = '',
    String status = 'gathering',
    bool requested = false,
  }) {
    return AssistantReplyPolicy.matchingQuery(
      status: status,
      requested: requested,
      query: providedQuery,
      summary: summary,
      reply: reply,
      latestUserMessage: latest,
      userContext: caseContext,
    );
  }

  group('AssistantReplyPolicy', () {
    test('screenshot reply offers matching without action fields', () {
      expect(
        query(
          reply:
              'You can now tap the button to find lawyers through '
              'Askvocate’s own advocate matching screen.',
        ),
        caseContext,
      );
      expect(
        query(
          reply:
              'Tap Find matching lawyers to see advocates directly in '
              'this chat.',
        ),
        caseContext,
      );
    });

    test('explicit request uses case context without action fields', () {
      expect(query(latest: 'Show lawyers for this case.'), caseContext);
      expect(query(latest: 'Mere case ke liye vakil batao'), caseContext);
      expect(query(latest: 'इस मामले के लिए वकील दिखाओ।'), caseContext);
    });

    test(
      'provided query works without ready status and summary needs matching',
      () {
        expect(
          query(providedQuery: 'Document dispute in Delhi.'),
          'Document dispute in Delhi.',
        );
        expect(query(summary: 'Rental deposit dispute in Pune.'), '');
        expect(
          query(status: 'ready', summary: 'Rental deposit dispute in Pune.'),
          'Rental deposit dispute in Pune.',
        );
        expect(
          query(requested: true, summary: 'Rental deposit dispute in Pune.'),
          'Rental deposit dispute in Pune.',
        );
      },
    );

    test('ordinary chat and declined matching stay out of matching', () {
      expect(query(), '');
      expect(query(latest: "Don't recommend lawyers yet."), '');
      expect(
        query(status: 'out_of_scope', providedQuery: 'Unrelated query'),
        '',
      );
    });

    test('ready status offers matching and clamps query length', () {
      expect(
        query(status: 'ready', summary: 'Deposit dispute in Pune.'),
        'Deposit dispute in Pune.',
      );
      final longQuery = 'case details ' * 400;
      expect(query(providedQuery: longQuery).length, 2000);
    });

    test('cleanReply removes only a trailing boilerplate disclaimer', () {
      const reply = 'Keep your documents and receipts.';
      expect(
        AssistantReplyPolicy.cleanReply(
          '$reply\n\nI am not a lawyer. This is general information, '
          'not legal advice.',
        ),
        reply,
      );
      const substantive =
          'This is general information about collecting evidence. '
          'Keep your receipts.';
      expect(AssistantReplyPolicy.cleanReply(substantive), substantive);
    });

    test(
      'composeDisplayReply appends follow-up question and next steps once',
      () {
        const response = AssistantReply(
          status: 'gathering',
          reply: 'Keep the notice safe.',
          followUpQuestion: 'When did you receive the notice?',
          caseSummary: '',
          lawyerMatchingRequested: false,
          recommendationQuery: '',
          suggestedActions: ['Photograph the notice', 'Note the date'],
          disclaimer: '',
          provider: 'test',
        );
        final display = AssistantReplyPolicy.composeDisplayReply(response);
        expect(
          display,
          'Keep the notice safe.\n\nWhen did you receive the notice?'
          '\n\nSuggested next steps:\n• Photograph the notice\n• Note the date',
        );

        const duplicateQuestion = AssistantReply(
          status: 'gathering',
          reply: 'When did you receive the notice?',
          followUpQuestion: 'When did you receive the notice?',
          caseSummary: '',
          lawyerMatchingRequested: false,
          recommendationQuery: '',
          suggestedActions: [],
          disclaimer: '',
          provider: 'test',
        );
        expect(
          AssistantReplyPolicy.composeDisplayReply(duplicateQuestion),
          'When did you receive the notice?',
        );
      },
    );

    test('composeDisplayReply caps output at 4000 characters', () {
      final response = AssistantReply(
        status: 'gathering',
        reply: 'x' * 3990,
        followUpQuestion: 'Follow up?',
        caseSummary: '',
        lawyerMatchingRequested: false,
        recommendationQuery: '',
        suggestedActions: const ['Action'],
        disclaimer: '',
        provider: 'test',
      );
      expect(AssistantReplyPolicy.composeDisplayReply(response).length, 4000);
    });
  });
}
