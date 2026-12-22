import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/ids.dart';
import '../domain/lawyer_models.dart';

/// Talks to the FastAPI matching service (`/recommend`, `/lawyers/{id}`) and,
/// best-effort, syncs searches into the Spring backend's search history.
abstract interface class LawyerDiscoveryRepository {
  Future<LawyerMatchResult> match(
    String query, {
    bool recordInSearchHistory = true,
  });

  Future<LawyerProfile> fetchProfile(String recordId);
}

class LawyerDiscoveryRepositoryImpl implements LawyerDiscoveryRepository {
  LawyerDiscoveryRepositoryImpl({required this.api});

  final ApiClient api;

  @override
  Future<LawyerMatchResult> match(
    String query, {
    bool recordInSearchHistory = true,
  }) async {
    final data = await api.aiPost(
      ApiEndpoints.recommend,
      data: {'query': query, 'top_k': 10},
    );
    if (data is! Map) {
      throw const ApiException(
        message: 'The AI matching service returned an unexpected response. '
            'Please try again.',
      );
    }
    final json = Map<String, dynamic>.from(data);

    final rawLawyers = json['recommended_lawyers'];
    final lawyers = rawLawyers is List
        ? rawLawyers
            .whereType<Map>()
            .map(
              (item) =>
                  RecommendedLawyer.fromJson(Map<String, dynamic>.from(item)),
            )
            .toList()
        : <RecommendedLawyer>[];

    final needsClarification = json['needs_clarification'] == true;
    final question = (json['clarification_question'] ?? '').toString().trim();
    final detectedDomain = (json['detected_domain'] ?? '').toString().trim();
    final classificationReason =
        (json['classification_reason'] ?? '').toString().trim();

    if (recordInSearchHistory) {
      // History sync must never turn a successful match into a failure.
      try {
        await api.post(
          ApiEndpoints.searchHistory,
          data: {
            'query': query.trim(),
            'detectedDomain': detectedDomain.isEmpty
                ? 'Needs clarification'
                : detectedDomain,
            'classificationReason': classificationReason,
            'needsClarification': needsClarification,
            'clarificationQuestion': question,
            'lawyers': lawyers.map((l) => l.toHistoryLawyerJson()).toList(),
            'clientEntryId': newClientEntryId(),
            'clientCreatedAt': DateTime.now().millisecondsSinceEpoch,
          },
        );
      } catch (_) {
        // Ignore history sync errors; matching still succeeded.
      }
    }

    if (needsClarification) {
      return LawyerMatchClarification(
        query: query,
        question: question.isNotEmpty
            ? question
            : 'Please add a little more context so we can identify the right '
                'legal issue.',
      );
    }

    return LawyerMatchSuccess(
      query: query,
      detectedDomain:
          detectedDomain.isEmpty ? 'Recommended advocates' : detectedDomain,
      classificationReason: classificationReason,
      lawyers: lawyers,
    );
  }

  @override
  Future<LawyerProfile> fetchProfile(String recordId) async {
    final data = await api.aiGet(
      ApiEndpoints.lawyerProfile(Uri.encodeComponent(recordId)),
    );
    if (data is! Map) {
      throw const ApiException(
        message: 'The advocate profile could not be loaded. Please try again.',
      );
    }
    return LawyerProfile.fromJson(Map<String, dynamic>.from(data));
  }
}

final lawyerDiscoveryRepositoryProvider = Provider<LawyerDiscoveryRepository>(
  (ref) => LawyerDiscoveryRepositoryImpl(api: ref.watch(apiClientProvider)),
);

final lawyerProfileProvider = FutureProvider.family<LawyerProfile, String>(
  (ref, recordId) =>
      ref.watch(lawyerDiscoveryRepositoryProvider).fetchProfile(recordId),
  // Errors are shown with an explicit Try again action; no silent retries.
  retry: (_, _) => null,
);
