import 'assistant_models.dart';

/// Client-side reply shaping ported from the legacy Android app's
/// `LegalAssistantReplyPolicy`. The AI service normally fills these fields,
/// but this keeps older/plain-text provider answers and matching intents
/// consistent.
abstract final class AssistantReplyPolicy {
  static final _declinedMatching = RegExp(
    r"\b(?:do not|don't|don’t|stop|no need to)\b[^.!?\n]{0,60}"
    r"\b(?:find|show|recommend|suggest|connect|hire|get|talk|speak)\b"
    r"[^.!?\n]{0,60}\b(?:lawyers?|advocates?|attorneys?)\b",
    caseSensitive: false,
  );

  static final _lawyerRequest = RegExp(
    r"\b(?:find|show|recommend|suggest|connect|hire|get|talk|speak|"
    r"looking for|need|want)\b[^.!?\n]{0,100}"
    r"\b(?:lawyers?|advocates?|attorneys?|vakil|vakeel)\b"
    r"|\b(?:lawyers?|advocates?|attorneys?)\s+"
    r"(?:recommendations?|suggestions?)\b"
    r"|\b(?:vakil|vakeel)\b[^.!?\n]{0,60}"
    r"\b(?:batao|dikhao|chahiye|dhundo|chahta|chahti)\b"
    r"|(?:वकील|अधिवक्ता)[^.!?\n]{0,60}"
    r"(?:दिखा|बताओ|चाहिए|ढूंढ|खोज|चाहता|चाहती)",
    caseSensitive: false,
  );

  static final _matchingButton = RegExp(
    r"\b(?:tap|click|press|use)\b[^.!?\n]{0,60}\bbutton\b"
    r"[^.!?\n]{0,100}\b(?:lawyers?|advocates?|matching)\b"
    r"|\b(?:tap|click|press|use)\b[^.!?\n]{0,60}\bfind matching lawyers\b"
    r"|\b(?:connect(?:ing)?|connecting you|prepare|preparing)\b"
    r"[^.!?\n]{0,80}\b(?:lawyers?|advocates?|attorneys?)\b"
    r"|\b(?:help(?:ing)? you (?:find|connect|reach|get))\b"
    r"[^.!?\n]{0,80}\b(?:lawyers?|advocates?|attorneys?)\b"
    r"|\b(?:match(?:ing)? you|matched you)\b[^.!?\n]{0,80}"
    r"\b(?:lawyers?|advocates?|attorneys?)\b",
    caseSensitive: false,
  );

  static final _trailingDisclaimer = RegExp(
    r"(?:\s*(?:I(?: am|['’]m) not a lawyer[.!]?|"
    r"This is general (?:legal )?information(?: only)?[,; .–—-]+"
    r"(?:and )?not legal advice[.!]?|"
    r"This is not legal advice[.!]?))+$",
    caseSensitive: false,
  );

  /// Removes only a boilerplate disclaimer suffix from the reply.
  static String cleanReply(String text) =>
      text.replaceFirst(_trailingDisclaimer, '').trim();

  /// Builds the displayed reply text: cleaned answer, an optional follow-up
  /// question and suggested next steps. Capped to the persisted 4000-char
  /// message limit.
  static String composeDisplayReply(AssistantReply response) {
    final cleaned = cleanReply(response.reply);
    final buffer = StringBuffer(cleaned);
    final question = response.followUpQuestion.trim();
    if (question.isNotEmpty && !cleaned.contains(question)) {
      if (buffer.isNotEmpty) buffer.write('\n\n');
      buffer.write(question);
    }
    if (response.suggestedActions.isNotEmpty) {
      if (buffer.isNotEmpty) buffer.write('\n\n');
      buffer.write('Suggested next steps:');
      for (final action in response.suggestedActions) {
        buffer.write('\n• $action');
      }
    }
    final result = buffer.toString().trim();
    return result.length > 4000 ? result.substring(0, 4000) : result;
  }

  /// Resolves the standalone case query that powers the inline
  /// "Find matching lawyers" action. Returns an empty string when matching
  /// should not be offered.
  static String matchingQuery({
    required String status,
    required bool requested,
    required String query,
    required String summary,
    required String reply,
    required String latestUserMessage,
    required String userContext,
  }) {
    if (status == 'out_of_scope') return '';
    final declined = _declinedMatching.hasMatch(latestUserMessage);
    final available =
        status == 'ready' ||
        requested ||
        query.trim().isNotEmpty ||
        (_lawyerRequest.hasMatch(latestUserMessage) && !declined) ||
        _matchingButton.hasMatch(reply);
    if (!available) return '';
    var resolved = query.trim();
    if (resolved.isEmpty) resolved = summary.trim();
    if (resolved.isEmpty) resolved = userContext.trim();
    return resolved.length > 2000 ? resolved.substring(0, 2000) : resolved;
  }
}
