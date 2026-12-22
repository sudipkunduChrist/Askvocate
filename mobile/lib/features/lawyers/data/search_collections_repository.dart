import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/api_exception.dart';
import '../domain/lawyer_models.dart';

/// Client-only search history and saved searches, backed by the same Mongo
/// collections the web app uses (`/api/search-history`, `/api/saved-searches`).
abstract interface class SearchCollectionsRepository {
  Future<List<SearchHistoryEntry>> listHistory();
  Future<void> deleteHistory(String id);
  Future<void> saveSearch(String historyId);
  Future<List<SavedSearch>> listSaved();
  Future<void> deleteSaved(String id);
}

class SearchCollectionsRepositoryImpl implements SearchCollectionsRepository {
  SearchCollectionsRepositoryImpl({required this.api});

  final ApiClient api;

  @override
  Future<List<SearchHistoryEntry>> listHistory() async {
    final items = await _items(await api.get(ApiEndpoints.searchHistory));
    return items
        .map((item) => SearchHistoryEntry.fromJson(item))
        .toList();
  }

  @override
  Future<void> deleteHistory(String id) async {
    await api.delete(ApiEndpoints.searchHistoryItem(id));
  }

  @override
  Future<void> saveSearch(String historyId) async {
    await api.post(
      ApiEndpoints.savedSearches,
      data: {'historyId': historyId},
    );
  }

  @override
  Future<List<SavedSearch>> listSaved() async {
    final items = await _items(await api.get(ApiEndpoints.savedSearches));
    return items.map((item) => SavedSearch.fromJson(item)).toList();
  }

  @override
  Future<void> deleteSaved(String id) async {
    await api.delete(ApiEndpoints.savedSearch(id));
  }

  Future<List<Map<String, dynamic>>> _items(dynamic data) async {
    if (data is! Map) {
      throw const ApiException(
        message: 'The server returned an unexpected response. Please try again.',
      );
    }
    final raw = data['items'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }
}

final searchCollectionsRepositoryProvider =
    Provider<SearchCollectionsRepository>(
  (ref) => SearchCollectionsRepositoryImpl(api: ref.watch(apiClientProvider)),
);

final searchHistoryProvider = FutureProvider<List<SearchHistoryEntry>>(
  (ref) => ref.watch(searchCollectionsRepositoryProvider).listHistory(),
  retry: (_, _) => null,
);

final savedSearchesProvider = FutureProvider<List<SavedSearch>>(
  (ref) => ref.watch(searchCollectionsRepositoryProvider).listSaved(),
  retry: (_, _) => null,
);
