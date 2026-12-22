import 'package:flutter/foundation.dart';

import '../../../core/utils/date_format.dart';
import '../../../core/utils/name_initials.dart';
import '../../lawyers/domain/lawyer_models.dart';

String _text(Object? value) {
  if (value == null) return '';
  final text = value.toString().trim();
  return text == 'null' || text.toLowerCase() == 'nan' ? '' : text;
}

double _double(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse(_text(value)) ?? 0;
}

int _int(Object? value) {
  if (value is num) return value.toInt();
  return int.tryParse(_text(value)) ?? 0;
}

int _yearsFromExperience(Object? value) {
  if (value is num) return value.toInt();
  final match = RegExp(r'\d+').firstMatch(_text(value));
  return match == null ? 0 : int.tryParse(match.group(0)!) ?? 0;
}

int _timestampMillis(Object? value) {
  if (value is num) return value.toInt();
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed.millisecondsSinceEpoch;
    return int.tryParse(value) ?? 0;
  }
  return 0;
}

/// One inline lawyer match returned by `POST /recommend` while chatting with
/// the Legal Assistant.
///
/// Serialized with the same field names as the legacy Android app so saved
/// chats in `saved_ai_chat` remain readable from both clients.
@immutable
class AssistantLawyer {
  const AssistantLawyer({
    required this.id,
    required this.name,
    required this.specialty,
    required this.rating,
    required this.reviewCount,
    required this.location,
    required this.bio,
    required this.yearsExperience,
    required this.isVerified,
    required this.consultationFee,
  });

  final String id;
  final String name;
  final String specialty;
  final double rating;
  final int reviewCount;
  final String location;
  final String bio;
  final int yearsExperience;
  final bool isVerified;
  final int consultationFee;

  String get displayName => name.isEmpty ? 'Advocate' : name;
  String get initials => nameInitials(displayName);

  factory AssistantLawyer.fromRecommended(RecommendedLawyer lawyer) {
    return AssistantLawyer(
      id: lawyer.id,
      name: lawyer.displayName,
      specialty: lawyer.primaryPractice,
      rating: lawyer.rating,
      reviewCount: 0,
      location: lawyer.city.isEmpty ? 'Location not listed' : lawyer.city,
      bio: lawyer.secondaryPractice,
      yearsExperience: lawyer.yearsExperience,
      isVerified: true,
      consultationFee: lawyer.consultationFee,
    );
  }

  factory AssistantLawyer.fromJson(Map<String, dynamic> json) {
    return AssistantLawyer(
      id: _text(json['id']).isNotEmpty
          ? _text(json['id'])
          : (_text(json['lawyerId']).isNotEmpty
                ? _text(json['lawyerId'])
                : _text(json['record_id'])),
      name: _text(json['name']).isNotEmpty
          ? _text(json['name'])
          : (_text(json['advocate_name']).isNotEmpty
                ? _text(json['advocate_name'])
                : 'Advocate'),
      specialty: _text(json['specialty']).isNotEmpty
          ? _text(json['specialty'])
          : (_text(json['practice_area_primary']).isNotEmpty
                ? _text(json['practice_area_primary'])
                : 'Legal practice'),
      rating: _double(json['rating']) != 0
          ? _double(json['rating'])
          : _double(json['profile_rating']),
      reviewCount: _int(json['reviewCount']),
      location: _text(json['location']).isNotEmpty
          ? _text(json['location'])
          : (_text(json['city']).isNotEmpty
                ? _text(json['city'])
                : 'Location not listed'),
      bio: _text(json['bio']).isNotEmpty
          ? _text(json['bio'])
          : _text(json['practice_area_secondary']),
      yearsExperience: _yearsFromExperience(
        json['yearsExperience'] ??
            (_text(json['experience_level']).isNotEmpty
                ? json['experience_level']
                : json['years_of_experience']),
      ),
      isVerified: json['isVerified'] is bool
          ? json['isVerified'] as bool
          : true,
      consultationFee: _int(json['consultationFee']) != 0
          ? _int(json['consultationFee'])
          : _int(json['consultation_fee_inr']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'specialty': specialty,
    'rating': rating,
    'reviewCount': reviewCount,
    'location': location,
    'bio': bio,
    'yearsExperience': yearsExperience,
    'isVerified': isVerified,
    'consultationFee': consultationFee,
  };
}

sealed class AssistantMatchResult {
  const AssistantMatchResult();

  Map<String, dynamic> toJson();

  static AssistantMatchResult? fromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    switch (_text(json['type'])) {
      case 'clarification':
        return AssistantMatchClarification(
          question: _text(json['question']),
          originalQuery: _text(json['originalQuery']),
        );
      case 'success':
        final raw = json['lawyers'];
        final lawyers = raw is List
            ? raw
                  .whereType<Map>()
                  .map(
                    (item) => AssistantLawyer.fromJson(
                      Map<String, dynamic>.from(item),
                    ),
                  )
                  .toList()
            : <AssistantLawyer>[];
        return AssistantMatchSuccess(
          detectedDomain: _text(json['detectedDomain']),
          lawyers: lawyers,
        );
      default:
        return null;
    }
  }
}

class AssistantMatchClarification extends AssistantMatchResult {
  const AssistantMatchClarification({
    required this.question,
    required this.originalQuery,
  });

  final String question;
  final String originalQuery;

  @override
  Map<String, dynamic> toJson() => {
    'type': 'clarification',
    'question': question,
    'originalQuery': originalQuery,
  };
}

class AssistantMatchSuccess extends AssistantMatchResult {
  const AssistantMatchSuccess({
    required this.detectedDomain,
    required this.lawyers,
  });

  final String detectedDomain;
  final List<AssistantLawyer> lawyers;

  @override
  Map<String, dynamic> toJson() => {
    'type': 'success',
    'detectedDomain': detectedDomain,
    'lawyers': lawyers.map((lawyer) => lawyer.toJson()).toList(),
  };
}

const Object _unset = Object();

/// One bubble in the Legal Assistant conversation (matches the persisted
/// `saved_ai_chat` message shape).
@immutable
class AssistantMessage {
  const AssistantMessage({
    required this.id,
    required this.text,
    required this.timestamp,
    required this.isUser,
    this.recommendationQuery = '',
    this.isMatching = false,
    this.matchingResult,
    this.matchingError,
  });

  static const welcomeId = 'welcome';

  final String id;
  final String text;
  final String timestamp;
  final bool isUser;
  final String recommendationQuery;
  final bool isMatching;
  final AssistantMatchResult? matchingResult;
  final String? matchingError;

  bool get isWelcome => id == welcomeId;

  /// Returns the query to send to `/recommend`, optionally expanding a
  /// pending clarification answer within the 2000 character API limit.
  String? matchingQueryFor([String? clarificationAnswer]) {
    if (isUser || isMatching || matchingResult is AssistantMatchSuccess) {
      return null;
    }
    if (clarificationAnswer == null) return recommendationQuery;
    final clarification = matchingResult;
    if (clarification is! AssistantMatchClarification) return null;
    final answer = clarificationAnswer.trim();
    if (answer.length < 2) return null;
    final clippedAnswer = answer.length > 1000
        ? answer.substring(0, 1000)
        : answer;
    const prefix = '\nClarification: ';
    final suffix = '$prefix$clippedAnswer';
    final maxBase = 2000 - suffix.length;
    final base = clarification.originalQuery.length > maxBase
        ? clarification.originalQuery.substring(0, maxBase)
        : clarification.originalQuery;
    return '$base$suffix';
  }

  AssistantMessage copyWith({
    String? id,
    String? text,
    String? timestamp,
    bool? isUser,
    String? recommendationQuery,
    bool? isMatching,
    Object? matchingResult = _unset,
    Object? matchingError = _unset,
  }) {
    return AssistantMessage(
      id: id ?? this.id,
      text: text ?? this.text,
      timestamp: timestamp ?? this.timestamp,
      isUser: isUser ?? this.isUser,
      recommendationQuery: recommendationQuery ?? this.recommendationQuery,
      isMatching: isMatching ?? this.isMatching,
      matchingResult: identical(matchingResult, _unset)
          ? this.matchingResult
          : matchingResult as AssistantMatchResult?,
      matchingError: identical(matchingError, _unset)
          ? this.matchingError
          : matchingError as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'role': isUser ? 'user' : 'assistant',
    'content': text,
    'timestamp': timestamp,
    'recommendationQuery': recommendationQuery,
    if (matchingError != null && matchingError!.isNotEmpty)
      'matchingError': matchingError,
    if (matchingResult != null) 'matchingResult': matchingResult!.toJson(),
  };

  factory AssistantMessage.fromJson(Map<String, dynamic> json) {
    final rawMatch = json['matchingResult'];
    return AssistantMessage(
      id: _text(json['id']),
      text: _text(json['content']),
      timestamp: _text(json['timestamp']),
      isUser: _text(json['role']) == 'user',
      recommendationQuery: _text(json['recommendationQuery']),
      matchingResult: rawMatch is Map
          ? AssistantMatchResult.fromJson(Map<String, dynamic>.from(rawMatch))
          : null,
      matchingError: _text(json['matchingError']).isEmpty
          ? null
          : _text(json['matchingError']),
    );
  }
}

/// Response from `POST /legal-assistant/chat`.
@immutable
class AssistantReply {
  const AssistantReply({
    required this.status,
    required this.reply,
    required this.followUpQuestion,
    required this.caseSummary,
    required this.lawyerMatchingRequested,
    required this.recommendationQuery,
    required this.suggestedActions,
    required this.disclaimer,
    required this.provider,
  });

  final String status;
  final String reply;
  final String followUpQuestion;
  final String caseSummary;
  final bool lawyerMatchingRequested;
  final String recommendationQuery;
  final List<String> suggestedActions;
  final String disclaimer;
  final String provider;

  factory AssistantReply.fromJson(Map<String, dynamic> json) {
    final reply = _text(json['reply']);
    if (reply.isEmpty) {
      throw const FormatException('The legal guide returned an empty reply.');
    }
    final rawActions = json['suggested_actions'];
    final actions = rawActions is List
        ? rawActions
              .map(_text)
              .where((action) => action.isNotEmpty)
              .take(6)
              .toList()
        : const <String>[];
    final status = _text(json['status']).toLowerCase();
    return AssistantReply(
      status:
          const {
            'gathering',
            'ready',
            'out_of_scope',
            'urgent',
          }.contains(status)
          ? status
          : 'gathering',
      reply: reply,
      followUpQuestion: _text(json['follow_up_question']),
      caseSummary: _text(json['case_summary']),
      lawyerMatchingRequested: json['lawyer_matching_requested'] == true,
      recommendationQuery: _text(json['recommendation_query']),
      suggestedActions: actions,
      disclaimer: _text(json['disclaimer']),
      provider: _text(json['provider']),
    );
  }
}

/// Saved chat row from `GET /api/ai-chats`.
@immutable
class AssistantChatSummary {
  const AssistantChatSummary({
    required this.id,
    required this.title,
    required this.updatedAtMillis,
    required this.messageCount,
  });

  final String id;
  final String title;
  final int updatedAtMillis;
  final int messageCount;

  factory AssistantChatSummary.fromJson(Map<String, dynamic> json) {
    return AssistantChatSummary(
      id: _text(json['id']),
      title: _text(json['title']).isEmpty
          ? 'Legal guide chat'
          : _text(json['title']),
      updatedAtMillis: _timestampMillis(json['updatedAt']),
      messageCount: _int(json['messageCount']),
    );
  }
}

/// One user/assistant turn sent to `POST /legal-assistant/chat`.
@immutable
class AssistantTurn {
  const AssistantTurn({required this.role, required this.content});

  final String role;
  final String content;

  Map<String, dynamic> toJson() => {'role': role, 'content': content};
}

const _welcomeText =
    'Tell me what happened in your own words. I’ll ask a few focused '
    'questions, explain practical next steps, and help you decide what kind '
    'of advocate may be useful. Please don’t share passwords, Aadhaar numbers, '
    'bank details, or exact document numbers.';

AssistantMessage assistantWelcomeMessage({DateTime? now}) {
  final time = now ?? DateTime.now();
  return AssistantMessage(
    id: AssistantMessage.welcomeId,
    text: _welcomeText,
    timestamp: formatClockTime(time),
    isUser: false,
  );
}
