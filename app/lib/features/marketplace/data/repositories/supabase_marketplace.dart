import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/media/gallery_image.dart';
import '../../../communities/domain/repositories/community_repository.dart';
import '../../domain/repositories/marketplace_repository.dart';

typedef _Row = Map<String, dynamic>;

class SupabaseMarketplace implements MarketplaceRepository {
  SupabaseMarketplace(this.client);
  final SupabaseClient client;

  Future<void> _removeBestEffort(String path) async {
    try {
      await client.storage.from('marketplace-media').remove([path]);
    } catch (_) {
      // Un objeto previo puede haber sido eliminado ya o no pertenecer al usuario.
    }
  }

  Future<String> _upload(String listingId, GalleryImage photo) async {
    final path = '$listingId/${newMediaId()}.${photo.extension}';
    await client.storage
        .from('marketplace-media')
        .uploadBinary(
          path,
          photo.bytes,
          fileOptions: FileOptions(contentType: photo.mime, upsert: false),
        );
    return path;
  }

  static MarketplaceListingItem _decodeItem(_Row row) => MarketplaceListingItem(
    id: row['id'] as String,
    communityId: row['community_id'] as String,
    communityName: row['community_name'] as String,
    sellerId: row['seller_id'] as String,
    sellerName: row['seller_name'] as String,
    sellerNickname: row['seller_nickname'] as String,
    title: row['title'] as String,
    description: row['description'] as String,
    priceCents: (row['price_cents'] as num).toInt(),
    currency: (row['currency'] as String).trim(),
    status: ListingStatus.values.byName(row['status'] as String),
    createdAt: DateTime.parse(row['created_at'] as String).toUtc(),
    coverPath: row['cover_path'] as String?,
    mediaCount: (row['media_count'] as num).toInt(),
    isSeller: row['is_seller'] as bool,
  );

  @override
  Future<GalleryImage?> choosePhoto() => pickGalleryImage();

  @override
  Future<Uri> privatePhoto(String path) async {
    final url = await client.storage
        .from('marketplace-media')
        .createSignedUrl(path, 300);
    return Uri.parse(url);
  }

  @override
  Future<List<MarketplaceListingItem>> listListings(
    MarketplaceFilter filter, {
    int offset = 0,
    int limit = 20,
  }) async {
    final rows = await client.rpc<List<dynamic>>(
      'list_marketplace_listings',
      params: {
        'search_query': filter.query.trim().isEmpty
            ? null
            : filter.query.trim(),
        'community_value': filter.communityId,
        'status_value': filter.status.rpcValue,
        'min_price_cents': filter.minPriceCents,
        'max_price_cents': filter.maxPriceCents,
        'sort_by': filter.sort.rpcValue,
        'page_offset': offset,
        'page_size': limit,
      },
    );
    return rows.cast<_Row>().map(_decodeItem).toList(growable: false);
  }

  @override
  Future<List<MarketplaceListingItem>> listMyListings({
    ListingStatus? status,
    int offset = 0,
    int limit = 20,
  }) async {
    final rows = await client.rpc<List<dynamic>>(
      'my_marketplace_listings',
      params: {
        'status_value': status?.name,
        'page_offset': offset,
        'page_size': limit,
      },
    );
    return rows.cast<_Row>().map(_decodeItem).toList(growable: false);
  }

  @override
  Future<MarketplaceListingDetail?> findListing(String id) async {
    final row = await client.rpc<_Row?>(
      'listing_details',
      params: {'target_id': id},
    );
    if (row == null) return null;
    final rawPaths = row['photo_paths'] as List<dynamic>? ?? const [];
    return MarketplaceListingDetail(
      id: row['id'] as String,
      communityId: row['community_id'] as String,
      communityName: row['community_name'] as String,
      sellerId: row['seller_id'] as String,
      sellerName: row['seller_name'] as String,
      sellerNickname: row['seller_nickname'] as String,
      sellerAvatarPath: row['seller_avatar_path'] as String?,
      title: row['title'] as String,
      description: row['description'] as String,
      priceCents: (row['price_cents'] as num).toInt(),
      currency: (row['currency'] as String).trim(),
      status: ListingStatus.values.byName(row['status'] as String),
      createdAt: DateTime.parse(row['created_at'] as String).toUtc(),
      isSeller: row['is_seller'] as bool,
      photoPaths: rawPaths.cast<String>(),
    );
  }

  @override
  Future<String> publish(MarketplaceDraft draft) async {
    if (draft.error != null) throw ArgumentError(draft.error);
    final uploaded = <String>[];
    final listingId = newMediaId();
    try {
      for (final photo in draft.photos) {
        uploaded.add(await _upload(listingId, photo));
      }
      return await client.rpc<String>(
        'publish_marketplace_listing',
        params: {
          'community_value': draft.communityId,
          'title_value': draft.title.trim(),
          'description_value': draft.description.trim(),
          'price_cents_value': draft.priceCents,
          'photo_paths_value': uploaded,
        },
      );
    } catch (_) {
      for (final path in uploaded) {
        await _removeBestEffort(path);
      }
      rethrow;
    }
  }

  @override
  Future<void> updateListing(MarketplaceUpdateDraft draft) async {
    if (draft.error != null) throw ArgumentError(draft.error);
    final uploaded = <String>[];
    try {
      for (final photo in draft.addedPhotos) {
        uploaded.add(await _upload(draft.listingId, photo));
      }
      await client.rpc<dynamic>(
        'update_marketplace_listing',
        params: {
          'target_id': draft.listingId,
          'title_value': draft.title.trim(),
          'description_value': draft.description.trim(),
          'price_cents_value': draft.priceCents,
          'add_photo_paths_value': uploaded,
          'remove_photo_paths_value': draft.removedPhotoPaths,
        },
      );
    } catch (_) {
      for (final path in uploaded) {
        await _removeBestEffort(path);
      }
      rethrow;
    }
    for (final removed in draft.removedPhotoPaths) {
      await _removeBestEffort(removed);
    }
  }

  @override
  Future<void> setStatus(String id, ListingStatus status) async {
    await client.rpc<dynamic>(
      'set_listing_status',
      params: {'target_id': id, 'status_value': status.name},
    );
  }
}
