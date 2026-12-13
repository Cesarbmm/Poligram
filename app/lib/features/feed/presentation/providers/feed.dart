import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/backend.dart';
import '../../../auth/presentation/providers/account.dart';
import '../../data/repositories/supabase_feed.dart';
import '../../domain/repositories/feed_repository.dart';

final feedRepository = Provider<FeedRepository>(
  (ref) => SupabaseFeed(ref.watch(backend)),
);
final feed = FutureProvider.autoDispose((ref) {
  ref.watch(account.select((value) => value.value?.profile?.id));
  ref.watch(recommendationRevision);
  return ref.watch(feedRepository).rankedFeed();
});
final postDetails = FutureProvider.autoDispose.family<FeedPost?, String>((
  ref,
  id,
) {
  ref.watch(account.select((value) => value.value?.profile?.id));
  return ref.watch(feedRepository).findPost(id);
});
final postPhoto = FutureProvider.autoDispose.family<Uri, String>((ref, path) {
  ref.watch(account.select((value) => value.value?.profile?.id));
  return ref.watch(feedRepository).privatePhoto(path);
});
