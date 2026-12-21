import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../data/lawyer_discovery_repository.dart';
import '../domain/lawyer_models.dart';

/// One bubble in the lawyer-matching chat.
sealed class FindLawyersChatItem {
  const FindLawyersChatItem();
}

class UserChatItem extends FindLawyersChatItem {
  const UserChatItem(this.text);

  final String text;
}

class AssistantResultItem extends FindLawyersChatItem {
  const AssistantResultItem(this.result);

  final LawyerMatchSuccess result;
}

class AssistantClarificationItem extends FindLawyersChatItem {
  const AssistantClarificationItem(this.question);

  final String question;
}

class AssistantErrorItem extends FindLawyersChatItem {
  const AssistantErrorItem({required this.message, required this.query});

  final String message;
  final String query;
}

@immutable
class FindLawyersState {
  const FindLawyersState({
    this.items = const [],
    this.loading = false,
    this.clarificationQuestion,
    this.baseQuery,
    this.lastFailedQuery,
    this.inputError,
  });

  final List<FindLawyersChatItem> items;
  final bool loading;

  /// Question currently awaiting an answer (only the last clarification asks).
  final String? clarificationQuestion;

  /// Original description used to compose the next clarification query.
  final String? baseQuery;

  final String? lastFailedQuery;
  final String? inputError;

  bool get isEmpty => items.isEmpty && !loading;

  FindLawyersState copyWith({
    List<FindLawyersChatItem>? items,
    bool? loading,
    Object? clarificationQuestion = _unset,
    Object? baseQuery = _unset,
    Object? lastFailedQuery = _unset,
    Object? inputError = _unset,
  }) {
    return FindLawyersState(
      items: items ?? this.items,
      loading: loading ?? this.loading,
      clarificationQuestion: identical(clarificationQuestion, _unset)
          ? this.clarificationQuestion
          : clarificationQuestion as String?,
      baseQuery: identical(baseQuery, _unset)
          ? this.baseQuery
          : baseQuery as String?,
      lastFailedQuery: identical(lastFailedQuery, _unset)
          ? this.lastFailedQuery
          : lastFailedQuery as String?,
      inputError: identical(inputError, _unset)
          ? this.inputError
          : inputError as String?,
    );
  }
}

const Object _unset = Object();

/// Drives one lawyer-matching chat session: describes the case, handles the
/// clarification round-trip, retries failed requests and restores a session
/// from a stored search-history entry.
class FindLawyersController extends ChangeNotifier {
  FindLawyersController({required this.repository, this.onMatchRecorded});

  /// Mirrors the AI service's `RecommendationRequest` bounds (8..2000 chars).
  static const minQueryLength = 8;
  static const maxQueryLength = 2000;
  static const _clarificationPrefix = '\nClarification: ';
  static const _maxAnswerLength = 500;
  static const _defaultClarificationQuestion =
      'Please add a little more context so we can identify the right '
      'legal issue.';

  final LawyerDiscoveryRepository repository;
  final VoidCallback? onMatchRecorded;

  FindLawyersState _state = const FindLawyersState();
  bool _disposed = false;

  FindLawyersState get state => _state;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _emit(FindLawyersState next) {
    if (_disposed) return;
    _state = next;
    notifyListeners();
  }

  void reset() => _emit(const FindLawyersState());

  void clearInputError() {
    if (_state.inputError == null) return;
    _emit(_state.copyWith(inputError: null));
  }

  Future<void> search(String rawQuery) async {
    if (_state.loading) return;
    final query = rawQuery.trim();
    if (query.length < minQueryLength) {
      _emit(_state.copyWith(
        inputError: 'Please describe the legal issue in a little more detail.',
      ));
      return;
    }
    if (query.length > maxQueryLength) {
      _emit(_state.copyWith(
        inputError: 'Please keep the case description under '
            '$maxQueryLength characters.',
      ));
      return;
    }
    await _send(query, userDisplay: query);
  }

  Future<void> submitClarification(String answer) async {
    if (_state.loading || _state.clarificationQuestion == null) return;
    final trimmed = answer.trim();
    if (trimmed.length < 2) {
      _emit(_state.copyWith(
        inputError: 'Please answer this question to continue',
      ));
      return;
    }
    final answerText = trimmed.length > _maxAnswerLength
        ? trimmed.substring(0, _maxAnswerLength)
        : trimmed;
    final base = _state.baseQuery ?? '';
    final roomForOriginal =
        maxQueryLength - _clarificationPrefix.length - answerText.length;
    var trimmedBase = base;
    if (trimmedBase.length > roomForOriginal) {
      trimmedBase = trimmedBase.substring(0, roomForOriginal).trimRight();
    }
    final expanded = '$trimmedBase$_clarificationPrefix$answerText';
    await _send(expanded, userDisplay: answerText);
  }

  Future<void> retry() async {
    if (_state.loading) return;
    final query = _state.lastFailedQuery;
    if (query == null || query.isEmpty) return;
    final items = [..._state.items];
    if (items.isNotEmpty && items.last is AssistantErrorItem) {
      items.removeLast();
    }
    _emit(_state.copyWith(items: items, inputError: null));
    await _send(query);
  }

  Future<void> _send(String query, {String? userDisplay}) async {
    var items = _state.items;
    if (userDisplay != null) {
      items = [...items, UserChatItem(userDisplay)];
    }
    _emit(FindLawyersState(
      items: items,
      loading: true,
      lastFailedQuery: query,
      baseQuery: query,
    ));
    try {
      final result = await repository.match(query);
      if (_disposed) return;
      final nextItems = [..._state.items];
      String? clarification;
      var baseQuery = query;
      switch (result) {
        case LawyerMatchSuccess():
          nextItems.add(AssistantResultItem(result));
        case LawyerMatchClarification():
          final question = result.question.isNotEmpty
              ? result.question
              : _defaultClarificationQuestion;
          nextItems.add(AssistantClarificationItem(question));
          clarification = question;
          baseQuery = result.query;
      }
      _emit(FindLawyersState(
        items: nextItems,
        clarificationQuestion: clarification,
        baseQuery: baseQuery,
      ));
      onMatchRecorded?.call();
    } on ApiException catch (error) {
      if (_disposed) return;
      _fail(query, _friendlyMessage(error));
    } catch (_) {
      if (_disposed) return;
      _fail(
        query,
        'Something went wrong while finding advocates. Please try again.',
      );
    }
  }

  void _fail(String query, String message) {
    _emit(FindLawyersState(
      items: [
        ..._state.items,
        AssistantErrorItem(message: message, query: query),
      ],
      baseQuery: query,
      lastFailedQuery: query,
    ));
  }

  String _friendlyMessage(ApiException error) {
    final message = error.message.trim();
    if (message.isEmpty) {
      return 'The lawyer matching service is temporarily unavailable. '
          'Please try again in a moment.';
    }
    return message;
  }

  /// Rehydrates the chat from a stored search-history entry. Clarification
  /// entries stay answerable; successful entries show their matched advocates.
  void restoreSession(SearchHistoryEntry entry) {
    final parts = entry.query.split(_clarificationPrefix);
    final items = <FindLawyersChatItem>[];
    final description = parts.first.trim();
    if (description.isNotEmpty) items.add(UserChatItem(description));
    for (final answer in parts.skip(1)) {
      final trimmed = answer.trim();
      if (trimmed.isNotEmpty) items.add(UserChatItem(trimmed));
    }

    if (entry.needsClarification && entry.lawyers.isEmpty) {
      final question = entry.clarificationQuestion.trim().isNotEmpty
          ? entry.clarificationQuestion.trim()
          : _defaultClarificationQuestion;
      items.add(AssistantClarificationItem(question));
      _emit(FindLawyersState(
        items: items,
        clarificationQuestion: question,
        baseQuery: entry.query,
      ));
      return;
    }

    final lawyers = entry.lawyers.map(_fromSnapshot).toList();
    items.add(AssistantResultItem(LawyerMatchSuccess(
      query: entry.query,
      detectedDomain: entry.detectedDomain.isNotEmpty
          ? entry.detectedDomain
          : 'Recommended advocates',
      classificationReason: entry.classificationReason,
      lawyers: lawyers,
    )));
    _emit(FindLawyersState(items: items, baseQuery: entry.query));
  }

  RecommendedLawyer _fromSnapshot(LawyerSnapshot snapshot) {
    return RecommendedLawyer(
      id: snapshot.lawyerId,
      name: snapshot.name,
      city: snapshot.location,
      primaryPractice: snapshot.specialty.isNotEmpty
          ? snapshot.specialty
          : 'Legal practice',
      secondaryPractice: '',
      experienceLevel: snapshot.yearsExperience > 0
          ? '${snapshot.yearsExperience} years'
          : '',
      yearsExperience: snapshot.yearsExperience,
      rating: snapshot.rating,
      consultationFee: snapshot.consultationFee,
      matchType: '',
    );
  }
}
