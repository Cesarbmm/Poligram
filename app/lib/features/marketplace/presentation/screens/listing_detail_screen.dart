import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/widgets/ui.dart';
import '../../../communities/domain/repositories/community_repository.dart';
import '../../../feed/presentation/screens/listing_card.dart';
import '../../domain/repositories/marketplace_repository.dart';
import '../providers/marketplace.dart';
import '../widgets/marketplace_widgets.dart';

class ListingDetailScreen extends ConsumerStatefulWidget {
  const ListingDetailScreen(this.id, {super.key});
  final String id;

  @override
  ConsumerState<ListingDetailScreen> createState() =>
      _ListingDetailScreenState();
}

class _ListingDetailScreenState extends ConsumerState<ListingDetailScreen> {
  final _pageController = PageController();
  int _pageIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _changeStatus(
    MarketplaceListingDetail item,
    ListingStatus nextStatus, {
    bool confirm = false,
  }) async {
    if (confirm) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('Cambiar a "${listingStatus(nextStatus)}"'),
          content: Text(
            nextStatus == ListingStatus.sold
                ? 'Un artículo vendido no podrá volver a editarse ni reactivarse.'
                : 'El artículo dejará de mostrarse para los demás estudiantes hasta que lo reactives.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      );
      if (accepted != true || !mounted) return;
    }

    try {
      await ref
          .read(marketplaceActions.notifier)
          .setStatus(item.id, nextStatus, communityId: item.communityId);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo actualizar el estado del artículo.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(marketplaceDetail(widget.id));
    final busy = ref.watch(marketplaceActions);

    return detailAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => FeatureState(
        'No pudimos cargar el artículo',
        'Verifica tu conexión e inténtalo de nuevo.',
        onRetry: () => ref.invalidate(marketplaceDetail(widget.id)),
      ),
      data: (item) {
        if (item == null) {
          return const FeatureState(
            'Artículo no disponible',
            'Puede haber sido retirado o pertenece a una comunidad privada.',
          );
        }
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 260,
                child: item.photoPaths.isEmpty
                    ? Container(
                        color: scheme.surfaceContainerHighest,
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.storefront_outlined,
                          size: 48,
                          color: scheme.onSurfaceVariant,
                        ),
                      )
                    : Stack(
                        children: [
                          PageView.builder(
                            controller: _pageController,
                            itemCount: item.photoPaths.length,
                            onPageChanged: (index) =>
                                setState(() => _pageIndex = index),
                            itemBuilder: (_, index) =>
                                MarketplacePrivateImage(item.photoPaths[index]),
                          ),
                          if (item.photoPaths.length > 1)
                            Positioned(
                              bottom: 10,
                              left: 0,
                              right: 0,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  for (
                                    var i = 0;
                                    i < item.photoPaths.length;
                                    i++
                                  )
                                    Container(
                                      width: 8,
                                      height: 8,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: i == _pageIndex
                                            ? Colors.white
                                            : Colors.white54,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    marketplacePrice(item.priceCents),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                MarketplaceStatusChip(item.status),
              ],
            ),
            const SizedBox(height: 8),
            Text(item.title, style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            Text(item.description, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.groups_outlined),
                title: Text(item.communityName),
                subtitle: const Text('Comunidad de publicación'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/comunidades/${item.communityId}'),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: StudentAvatar(item.sellerName),
                title: Text(item.sellerName),
                subtitle: Text('@${item.sellerNickname}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/personas/${item.sellerId}'),
              ),
            ),
            const SizedBox(height: 20),
            if (item.isSeller)
              _buildSellerActions(context, item, busy)
            else ...[
              FilledButton.icon(
                onPressed: () => context.push('/personas/${item.sellerId}'),
                icon: const Icon(Icons.person_outline),
                label: const Text('Ver perfil del vendedor'),
              ),
              const SizedBox(height: 8),
              Text(
                'Coordina la entrega directamente desde el perfil del vendedor.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildSellerActions(
    BuildContext context,
    MarketplaceListingDetail item,
    bool busy,
  ) {
    if (item.status == ListingStatus.sold) {
      return Text(
        'Este artículo fue marcado como vendido y ya no admite cambios.',
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (item.canEdit) ...[
          FilledButton.icon(
            onPressed: busy
                ? null
                : () => context.push('/marketplace/${item.id}/editar'),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Editar artículo'),
          ),
          const SizedBox(height: 8),
        ],
        if (item.status == ListingStatus.available) ...[
          OutlinedButton(
            onPressed: busy
                ? null
                : () => _changeStatus(item, ListingStatus.reserved),
            child: const Text('Marcar reservado'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: busy
                ? null
                : () => _changeStatus(item, ListingStatus.sold, confirm: true),
            child: const Text('Marcar vendido'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: busy
                ? null
                : () => _changeStatus(
                    item,
                    ListingStatus.withdrawn,
                    confirm: true,
                  ),
            child: const Text('Retirar publicación'),
          ),
        ] else if (item.status == ListingStatus.reserved) ...[
          OutlinedButton(
            onPressed: busy
                ? null
                : () => _changeStatus(item, ListingStatus.available),
            child: const Text('Volver a disponible'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: busy
                ? null
                : () => _changeStatus(item, ListingStatus.sold, confirm: true),
            child: const Text('Marcar vendido'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: busy
                ? null
                : () => _changeStatus(
                    item,
                    ListingStatus.withdrawn,
                    confirm: true,
                  ),
            child: const Text('Retirar publicación'),
          ),
        ] else if (item.status == ListingStatus.withdrawn) ...[
          FilledButton(
            onPressed: busy
                ? null
                : () => _changeStatus(item, ListingStatus.available),
            child: const Text('Reactivar artículo'),
          ),
        ],
      ],
    );
  }
}
