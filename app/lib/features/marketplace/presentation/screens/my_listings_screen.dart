import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/widgets/ui.dart';
import '../../../communities/domain/repositories/community_repository.dart';
import '../../../feed/presentation/screens/listing_card.dart';
import '../providers/marketplace.dart';
import '../widgets/marketplace_widgets.dart';

class MyListingsScreen extends ConsumerStatefulWidget {
  const MyListingsScreen({super.key});

  @override
  ConsumerState<MyListingsScreen> createState() => _MyListingsScreenState();
}

class _MyListingsScreenState extends ConsumerState<MyListingsScreen> {
  ListingStatus? _status;

  @override
  Widget build(BuildContext context) {
    final listingsAsync = ref.watch(myMarketplaceListings(_status));
    return RefreshIndicator(
      onRefresh: () async {
        ref.read(marketplaceRevision.notifier).bump();
        await ref.read(myMarketplaceListings(_status).future);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton.icon(
            onPressed: () => context.push('/marketplace/nuevo'),
            icon: const Icon(Icons.add),
            label: const Text('Publicar artículo'),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Todos'),
                  selected: _status == null,
                  onSelected: (_) => setState(() => _status = null),
                ),
                const SizedBox(width: 8),
                for (final status in ListingStatus.values) ...[
                  ChoiceChip(
                    label: Text(listingStatus(status)),
                    selected: _status == status,
                    onSelected: (_) => setState(() => _status = status),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          listingsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, _) => FeatureState(
              'No pudimos cargar tus publicaciones',
              'Inténtalo de nuevo en unos segundos.',
              onRetry: () => ref.invalidate(myMarketplaceListings(_status)),
            ),
            data: (items) {
              if (items.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: FeatureState(
                    'Sin publicaciones en esta vista',
                    'Los artículos que publiques aparecerán aquí.',
                  ),
                );
              }
              return Column(
                children: [
                  for (final item in items) ...[
                    MarketplaceListingTile(
                      item: item,
                      onTap: () => context.push('/marketplace/${item.id}'),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
