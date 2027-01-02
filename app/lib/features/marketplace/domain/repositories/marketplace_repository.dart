import '../../../../core/media/gallery_image.dart';
import '../../../communities/domain/repositories/community_repository.dart';

enum MarketplaceSort {
  newest('newest', 'Más recientes'),
  priceAsc('price_asc', 'Menor precio'),
  priceDesc('price_desc', 'Mayor precio');

  const MarketplaceSort(this.rpcValue, this.label);
  final String rpcValue;
  final String label;
}

enum MarketplaceStatusFilter {
  available('available', 'Disponibles'),
  reserved('reserved', 'Reservados'),
  active('active', 'Activos'),
  sold('sold', 'Vendidos'),
  all('all', 'Todos');

  const MarketplaceStatusFilter(this.rpcValue, this.label);
  final String rpcValue;
  final String label;
}

String marketplacePrice(int priceCents) => priceCents == 0
    ? 'Gratis'
    : 'US\$ ${(priceCents / 100).toStringAsFixed(2)}';

int? parsePriceToCents(String raw) {
  final normalized = raw.trim().replaceAll(',', '.');
  if (normalized.isEmpty) return null;
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(normalized)) return null;
  final parts = normalized.split('.');
  final dollars = int.tryParse(parts[0]);
  if (dollars == null) return null;
  final centsPart = parts.length == 2 ? parts[1].padRight(2, '0') : '00';
  final cents = int.tryParse(centsPart);
  if (cents == null) return null;
  final total = dollars * 100 + cents;
  if (total < 0 || total > 10000000) return null;
  return total;
}

class MarketplaceFilter {
  const MarketplaceFilter({
    this.query = '',
    this.communityId,
    this.status = MarketplaceStatusFilter.available,
    this.minPriceCents,
    this.maxPriceCents,
    this.sort = MarketplaceSort.newest,
  });

  final String query;
  final String? communityId;
  final MarketplaceStatusFilter status;
  final int? minPriceCents;
  final int? maxPriceCents;
  final MarketplaceSort sort;

  MarketplaceFilter copyWith({
    String? query,
    String? communityId,
    bool clearCommunity = false,
    MarketplaceStatusFilter? status,
    int? minPriceCents,
    bool clearMinPrice = false,
    int? maxPriceCents,
    bool clearMaxPrice = false,
    MarketplaceSort? sort,
  }) => MarketplaceFilter(
    query: query ?? this.query,
    communityId: clearCommunity ? null : (communityId ?? this.communityId),
    status: status ?? this.status,
    minPriceCents: clearMinPrice ? null : (minPriceCents ?? this.minPriceCents),
    maxPriceCents: clearMaxPrice ? null : (maxPriceCents ?? this.maxPriceCents),
    sort: sort ?? this.sort,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MarketplaceFilter &&
          other.query == query &&
          other.communityId == communityId &&
          other.status == status &&
          other.minPriceCents == minPriceCents &&
          other.maxPriceCents == maxPriceCents &&
          other.sort == sort;

  @override
  int get hashCode => Object.hash(
    query,
    communityId,
    status,
    minPriceCents,
    maxPriceCents,
    sort,
  );
}

class MarketplaceListingItem {
  const MarketplaceListingItem({
    required this.id,
    required this.communityId,
    required this.communityName,
    required this.sellerId,
    required this.sellerName,
    required this.sellerNickname,
    required this.title,
    required this.description,
    required this.priceCents,
    required this.currency,
    required this.status,
    required this.createdAt,
    required this.mediaCount,
    required this.isSeller,
    this.coverPath,
  });

  final String id;
  final String communityId;
  final String communityName;
  final String sellerId;
  final String sellerName;
  final String sellerNickname;
  final String title;
  final String description;
  final int priceCents;
  final String currency;
  final ListingStatus status;
  final DateTime createdAt;
  final String? coverPath;
  final int mediaCount;
  final bool isSeller;
}

class MarketplaceListingDetail {
  const MarketplaceListingDetail({
    required this.id,
    required this.communityId,
    required this.communityName,
    required this.sellerId,
    required this.sellerName,
    required this.sellerNickname,
    required this.title,
    required this.description,
    required this.priceCents,
    required this.currency,
    required this.status,
    required this.createdAt,
    required this.isSeller,
    required this.photoPaths,
    this.sellerAvatarPath,
  });

  final String id;
  final String communityId;
  final String communityName;
  final String sellerId;
  final String sellerName;
  final String sellerNickname;
  final String? sellerAvatarPath;
  final String title;
  final String description;
  final int priceCents;
  final String currency;
  final ListingStatus status;
  final DateTime createdAt;
  final bool isSeller;
  final List<String> photoPaths;

  bool get canEdit =>
      isSeller &&
      (status == ListingStatus.available || status == ListingStatus.reserved);
}

class MarketplaceDraft {
  const MarketplaceDraft({
    required this.communityId,
    required this.title,
    required this.description,
    required this.priceCents,
    this.photos = const [],
  });

  final String? communityId;
  final String title;
  final String description;
  final int? priceCents;
  final List<GalleryImage> photos;

  String? get error {
    if (communityId == null || communityId!.isEmpty) {
      return 'Selecciona una comunidad donde publicar.';
    }
    final titleLen = title.trim().runes.length;
    if (titleLen < 3 || titleLen > 120) {
      return 'Escribe un título de entre 3 y 120 caracteres.';
    }
    final descLen = description.trim().runes.length;
    if (descLen < 1 || descLen > 5000) {
      return 'Escribe una descripción de entre 1 y 5000 caracteres.';
    }
    if (priceCents == null || priceCents! < 0 || priceCents! > 10000000) {
      return 'Ingresa un precio válido entre US\$ 0.00 y US\$ 100 000.00.';
    }
    if (photos.length > 4) {
      return 'Puedes adjuntar hasta 4 imágenes.';
    }
    return null;
  }
}

class MarketplaceUpdateDraft {
  const MarketplaceUpdateDraft({
    required this.listingId,
    required this.title,
    required this.description,
    required this.priceCents,
    required this.existingPhotoCount,
    this.addedPhotos = const [],
    this.removedPhotoPaths = const [],
  });

  final String listingId;
  final String title;
  final String description;
  final int? priceCents;
  final int existingPhotoCount;
  final List<GalleryImage> addedPhotos;
  final List<String> removedPhotoPaths;

  String? get error {
    final titleLen = title.trim().runes.length;
    if (titleLen < 3 || titleLen > 120) {
      return 'Escribe un título de entre 3 y 120 caracteres.';
    }
    final descLen = description.trim().runes.length;
    if (descLen < 1 || descLen > 5000) {
      return 'Escribe una descripción de entre 1 y 5000 caracteres.';
    }
    if (priceCents == null || priceCents! < 0 || priceCents! > 10000000) {
      return 'Ingresa un precio válido entre US\$ 0.00 y US\$ 100 000.00.';
    }
    final resultingPhotos =
        existingPhotoCount - removedPhotoPaths.length + addedPhotos.length;
    if (resultingPhotos > 4) {
      return 'Puedes tener hasta 4 imágenes por artículo.';
    }
    return null;
  }
}

abstract interface class MarketplaceRepository {
  Future<GalleryImage?> choosePhoto();
  Future<Uri> privatePhoto(String path);
  Future<List<MarketplaceListingItem>> listListings(
    MarketplaceFilter filter, {
    int offset = 0,
    int limit = 20,
  });
  Future<List<MarketplaceListingItem>> listMyListings({
    ListingStatus? status,
    int offset = 0,
    int limit = 20,
  });
  Future<MarketplaceListingDetail?> findListing(String id);
  Future<String> publish(MarketplaceDraft draft);
  Future<void> updateListing(MarketplaceUpdateDraft draft);
  Future<void> setStatus(String id, ListingStatus status);
}
