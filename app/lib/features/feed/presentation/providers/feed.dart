import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/backend.dart';
import '../../../auth/presentation/providers/account.dart';
import '../../data/repositories/supabase_feed.dart';
import '../../domain/repositories/feed_repository.dart';

final feedRepository = Provider<FeedRepository>(
  (ref) => SupabaseFeed(ref.watch(backend)),
);

class SectionController extends Notifier<FeedSection> {
  @override
  FeedSection build() {
    ref.watch(account.select((a) => a.value?.profile?.id));
    return FeedSection.recommended;
  }

  void select(FeedSection section) => state = section;
}

final feedSection = NotifierProvider<SectionController, FeedSection>(
  SectionController.new,
);
const pageSize = 20;
final feed = FutureProvider.autoDispose((ref) {
  ref.watch(account.select((value) => value.value?.profile?.id));
  ref.watch(recommendationRevision);
  return ref
      .watch(feedRepository)
      .rankedFeed(section: ref.watch(feedSection), limit: pageSize);
});
final nextPage = FutureProvider.autoDispose
    .family<List<FeedPost>, ({int offset, String? snapshot})>((ref, key) {
      ref.watch(account.select((a) => a.value?.profile?.id));
      return ref
          .watch(feedRepository)
          .rankedFeed(
            section: ref.watch(feedSection),
            offset: key.offset,
            snapshot: key.snapshot,
            limit: pageSize,
          );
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
