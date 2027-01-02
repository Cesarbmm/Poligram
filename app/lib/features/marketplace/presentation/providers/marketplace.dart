import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/media/gallery_image.dart';
import '../../../communities/domain/repositories/community_repository.dart';
import '../../../communities/presentation/providers/communities.dart';
import '../../../feed/domain/repositories/feed_repository.dart';
import '../../../feed/presentation/providers/feed.dart';
import '../../data/repositories/supabase_marketplace.dart';
import '../../domain/repositories/marketplace_repository.dart';

final marketplaceRepository = Provider<MarketplaceRepository>(
  (ref) => SupabaseMarketplace(Supabase.instance.client),
);

class MarketplaceRevision extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final marketplaceRevision = NotifierProvider<MarketplaceRevision, int>(
  MarketplaceRevision.new,
);

final marketplaceCommunities =
    FutureProvider.autoDispose<List<CommunityChoice>>(
      (ref) => ref.watch(feedRepository).memberships(),
    );

final marketplacePhoto = FutureProvider.autoDispose.family<Uri, String>(
  (ref, path) => ref.watch(marketplaceRepository).privatePhoto(path),
);

final marketplaceListings = FutureProvider.autoDispose
    .family<List<MarketplaceListingItem>, MarketplaceFilter>((ref, filter) {
      ref.watch(marketplaceRevision);
      return ref.watch(marketplaceRepository).listListings(filter);
    });

final myMarketplaceListings = FutureProvider.autoDispose
    .family<List<MarketplaceListingItem>, ListingStatus?>((ref, status) {
      ref.watch(marketplaceRevision);
      return ref.watch(marketplaceRepository).listMyListings(status: status);
    });

final marketplaceDetail = FutureProvider.autoDispose
    .family<MarketplaceListingDetail?, String>((ref, id) {
      ref.watch(marketplaceRevision);
      return ref.watch(marketplaceRepository).findListing(id);
    });

class MarketplaceActions extends Notifier<bool> {
  @override
  bool build() => false;

  Future<GalleryImage?> choosePhoto() =>
      ref.read(marketplaceRepository).choosePhoto();

  Future<String> publish(MarketplaceDraft draft) async {
    if (state) throw StateError('Operación en curso');
    state = true;
    try {
      final id = await ref.read(marketplaceRepository).publish(draft);
      ref.read(marketplaceRevision.notifier).bump();
      if (draft.communityId != null) {
        ref.invalidate(communityListingsPreview(draft.communityId!));
      }
      ref.invalidate(shareableListings);
      return id;
    } finally {
      state = false;
    }
  }

  Future<void> update(
    MarketplaceUpdateDraft draft, {
    required String communityId,
  }) async {
    if (state) return;
    state = true;
    try {
      await ref.read(marketplaceRepository).updateListing(draft);
      ref.read(marketplaceRevision.notifier).bump();
      ref.invalidate(communityListingsPreview(communityId));
      ref.invalidate(shareableListings);
    } finally {
      state = false;
    }
  }

  Future<void> setStatus(
    String id,
    ListingStatus status, {
    required String communityId,
  }) async {
    if (state) return;
    state = true;
    try {
      await ref.read(marketplaceRepository).setStatus(id, status);
      ref.read(marketplaceRevision.notifier).bump();
      ref.invalidate(communityListingsPreview(communityId));
      ref.invalidate(shareableListings);
    } finally {
      state = false;
    }
  }
}

final marketplaceActions = NotifierProvider<MarketplaceActions, bool>(
  MarketplaceActions.new,
);
