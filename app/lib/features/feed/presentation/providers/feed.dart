import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/backend.dart';
import '../../../auth/presentation/providers/account.dart';
import '../../data/repositories/supabase_feed.dart';
import '../../../communities/domain/repositories/community_repository.dart';
import '../../../communities/data/repositories/supabase_events.dart';
import '../../domain/repositories/feed_repository.dart';

final publicationsRevision = Provider((ref) => Object());

final communityEventsRepository = Provider<CommunityEventsRepository>(
  (ref) => SupabaseEvents(ref.watch(backend)),
);
final eventDetails = FutureProvider.autoDispose.family<EventDetails?, String>((
  ref,
  id,
) {
  ref.watch(account.select((a) => a.value?.profile?.id));
  ref.watch(recommendationRevision);
  return ref.watch(communityEventsRepository).findEvent(id);
});

class EventActions extends Notifier<bool> {
  @override
  bool build() => false;

  Future<String?> publish(EventDraft draft) async {
    if (state || draft.error != null) return null;
    state = true;
    try {
      final id = await ref.read(communityEventsRepository).publish(draft);
      if (!ref.mounted) return null;
      ref.invalidate(publicationsRevision);
      ref.invalidate(feed);
      ref.read(feedSection.notifier).select(FeedSection.recommended);
      return id;
    } finally {
      if (ref.mounted) state = false;
    }
  }

  Future<void> reserve(String id) async {
    if (state) return;
    state = true;
    try {
      await ref.read(communityEventsRepository).reserveEvent(id);
      if (ref.mounted) ref.invalidate(eventDetails(id));
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

final eventActions = NotifierProvider.autoDispose<EventActions, bool>(
  EventActions.new,
);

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
final memberships = FutureProvider.autoDispose((ref) {
  ref.watch(account.select((a) => a.value?.profile?.id));
  return ref.watch(feedRepository).memberships();
});

final shareableListings = FutureProvider.autoDispose((ref) {
  ref.watch(account.select((a) => a.value?.profile?.id));
  return ref.watch(feedRepository).shareableListings();
});

class Publisher extends Notifier<bool> {
  @override
  bool build() => false;
  Future<PostPhoto?> choosePhoto() async {
    if (state) return null;
    state = true;
    try {
      return await ref.read(feedRepository).choosePhoto();
    } finally {
      if (ref.mounted) state = false;
    }
  }

  Future<String?> send(Draft draft) async {
    if (state || draft.error != null) return null;
    state = true;
    try {
      final id = await ref.read(feedRepository).publish(draft);
      if (!ref.mounted) return null;
      ref.invalidate(publicationsRevision);
      ref.read(feedSection.notifier).select(FeedSection.recommended);
      ref.invalidate(feed);
      return id;
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

final publisher = NotifierProvider.autoDispose<Publisher, bool>(Publisher.new);
final activity = FutureProvider.autoDispose.family<Activity, String>((ref, id) {
  ref.watch(account.select((a) => a.value?.profile?.id));
  ref.watch(recommendationRevision);
  return ref.watch(feedRepository).activity(id);
});

final comments = FutureProvider.autoDispose
    .family<List<Comment>, ({String id, int limit})>((ref, key) {
      ref.watch(account.select((a) => a.value?.profile?.id));
      ref.watch(recommendationRevision);
      return ref.watch(feedRepository).comments(key.id, key.limit);
    });

class Interaction extends Notifier<bool> {
  Interaction(this.id);
  final String id;
  @override
  bool build() => false;
  Future<bool> edit(String body) async {
    if (state || body.trim().isEmpty || body.trim().runes.length > 5000) {
      return false;
    }
    state = true;
    try {
      await ref.read(feedRepository).editPost(id, body.trim());
      if (!ref.mounted) return false;
      ref.invalidate(postDetails(id));
      ref.invalidate(publicationsRevision);
      ref.invalidate(feed);
      ref.invalidate(nextPage);
      return true;
    } finally {
      if (ref.mounted) state = false;
    }
  }

  Future<bool> send(PostAction action, String value) async {
    if (state || (action == PostAction.comment && value.trim().isEmpty)) {
      return false;
    }
    state = true;
    try {
      await ref.read(feedRepository).interact(id, action, value.trim());
      if (!ref.mounted) return false;
      ref.invalidate(activity(id));
      if (action == PostAction.comment) ref.invalidate(comments);
      if (action == PostAction.save &&
          ref.read(feedSection) == FeedSection.saved) {
        ref.invalidate(feed);
      }
      return true;
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

final interaction = NotifierProvider.autoDispose
    .family<Interaction, bool, String>(Interaction.new);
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
      ref.watch(recommendationRevision);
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
  ref.watch(recommendationRevision);
  return ref.watch(feedRepository).findPost(id);
});
final postPhoto = FutureProvider.autoDispose.family<Uri, String>((ref, path) {
  ref.watch(account.select((value) => value.value?.profile?.id));
  ref.watch(recommendationRevision);
  return ref.watch(feedRepository).privatePhoto(path);
});
