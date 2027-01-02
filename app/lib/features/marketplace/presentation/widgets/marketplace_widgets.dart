import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../communities/domain/repositories/community_repository.dart';
import '../../../feed/presentation/screens/listing_card.dart';
import '../../domain/repositories/marketplace_repository.dart';
import '../providers/marketplace.dart';

class MarketplaceStatusChip extends StatelessWidget {
  const MarketplaceStatusChip(this.status, {super.key});
  final ListingStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg) = switch (status) {
      ListingStatus.available => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      ListingStatus.reserved => (
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
      ),
      ListingStatus.sold => (
        scheme.surfaceContainerHighest,
        scheme.onSurfaceVariant,
      ),
      ListingStatus.withdrawn => (
        scheme.errorContainer,
        scheme.onErrorContainer,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        listingStatus(status),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: fg),
      ),
    );
  }
}

class MarketplacePrivateImage extends ConsumerWidget {
  const MarketplacePrivateImage(
    this.path, {
    this.height,
    this.width,
    this.fit = BoxFit.cover,
    super.key,
  });

  final String path;
  final double? height;
  final double? width;
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return ref
        .watch(marketplacePhoto(path))
        .when(
          loading: () => Container(
            height: height,
            width: width,
            color: scheme.surfaceContainerHighest,
            alignment: Alignment.center,
            child: const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
          error: (_, _) => Container(
            height: height,
            width: width,
            color: scheme.surfaceContainerHighest,
            alignment: Alignment.center,
            child: Icon(
              Icons.broken_image_outlined,
              color: scheme.onSurfaceVariant,
            ),
          ),
          data: (uri) => Image.network(
            uri.toString(),
            height: height,
            width: width,
            fit: fit,
            errorBuilder: (_, _, _) => Container(
              height: height,
              width: width,
              color: scheme.surfaceContainerHighest,
              alignment: Alignment.center,
              child: Icon(
                Icons.broken_image_outlined,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        );
  }
}

class MarketplaceListingTile extends StatelessWidget {
  const MarketplaceListingTile({
    required this.item,
    required this.onTap,
    super.key,
  });

  final MarketplaceListingItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 88,
                  height: 88,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (item.coverPath != null)
                        MarketplacePrivateImage(item.coverPath!)
                      else
                        Container(
                          color: scheme.surfaceContainerHighest,
                          child: Icon(
                            Icons.storefront_outlined,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      if (item.mediaCount > 1)
                        Positioned(
                          right: 4,
                          bottom: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${item.mediaCount}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            marketplacePrice(item.priceCents),
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        MarketplaceStatusChip(item.status),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.communityName} · @${item.sellerNickname}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
