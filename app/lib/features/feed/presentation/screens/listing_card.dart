import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/poligram_theme.dart';
import '../../../communities/domain/repositories/community_repository.dart';

String listingPrice(ListingSummary listing) =>
    'US\$ ${(listing.priceCents / 100).toStringAsFixed(2)}';

String listingStatus(ListingStatus status) => switch (status) {
  ListingStatus.available => 'Disponible',
  ListingStatus.reserved => 'Reservado',
  ListingStatus.sold => 'Vendido',
  ListingStatus.withdrawn => 'Retirado',
};

class ListingCard extends StatelessWidget {
  const ListingCard(this.listing, {this.onTap, super.key});
  final ListingSummary listing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(Space.md),
          child: Row(
            children: [
              Icon(Icons.storefront_outlined, color: colors.primary),
              const SizedBox(width: Space.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Marketplace', style: theme.textTheme.labelMedium),
                    Text(listing.title, style: theme.textTheme.titleMedium),
                    const SizedBox(height: Space.xs),
                    Text(
                      '${listingPrice(listing)} · ${listingStatus(listing.status)}',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              if (onTap != null) const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}
