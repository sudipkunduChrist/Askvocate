import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/home_repository.dart';
import '../domain/home_models.dart';

final homeRepositoryProvider = Provider<HomeRepository>((ref) {
  return const SampleHomeRepository();
});

final homeFeedProvider = FutureProvider<HomeFeed>(
  (ref) => ref.watch(homeRepositoryProvider).fetchFeed(),
  retry: (_, _) => null,
);
