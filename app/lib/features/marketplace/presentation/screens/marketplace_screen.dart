import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/widgets/ui.dart';
import '../../domain/repositories/marketplace_repository.dart';
import '../providers/marketplace.dart';
import '../widgets/marketplace_widgets.dart';

class MarketplaceScreen extends ConsumerStatefulWidget {
  const MarketplaceScreen({super.key});

  @override
  ConsumerState<MarketplaceScreen> createState() => _MarketplaceScreenState();
}

class _MarketplaceScreenState extends ConsumerState<MarketplaceScreen> {
  final _searchController = TextEditingController();
  MarketplaceFilter _filter = const MarketplaceFilter();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _applySearch() {
    setState(() {
      _filter = _filter.copyWith(query: _searchController.text.trim());
    });
  }

  Future<void> _openPriceSheet() async {
    final minCtrl = TextEditingController(
      text: _filter.minPriceCents == null
          ? ''
          : (_filter.minPriceCents! / 100).toStringAsFixed(2),
    );
    final maxCtrl = TextEditingController(
      text: _filter.maxPriceCents == null
          ? ''
          : (_filter.maxPriceCents! / 100).toStringAsFixed(2),
    );
    String? error;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(context).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Rango de precio (USD)',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: minCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(labelText: 'Mínimo'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: maxCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(labelText: 'Máximo'),
                    ),
                  ),
                ],
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                InlineError(error!),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _filter = _filter.copyWith(
                          clearMinPrice: true,
                          clearMaxPrice: true,
                        );
                      });
                      Navigator.pop(sheetContext);
                    },
                    child: const Text('Limpiar'),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () {
                      final minRaw = minCtrl.text.trim();
                      final maxRaw = maxCtrl.text.trim();
                      final minCents = minRaw.isEmpty
                          ? null
                          : parsePriceToCents(minRaw);
                      final maxCents = maxRaw.isEmpty
                          ? null
                          : parsePriceToCents(maxRaw);
                      if ((minRaw.isNotEmpty && minCents == null) ||
                          (maxRaw.isNotEmpty && maxCents == null)) {
                        setSheetState(
                          () => error = 'Ingresa montos válidos (ej. 12.50).',
                        );
                        return;
                      }
                      if (minCents != null &&
                          maxCents != null &&
                          minCents > maxCents) {
                        setSheetState(
                          () => error =
                              'El mínimo no puede ser mayor que el máximo.',
                        );
                        return;
                      }
                      setState(() {
                        _filter = _filter.copyWith(
                          minPriceCents: minCents,
                          clearMinPrice: minCents == null,
                          maxPriceCents: maxCents,
                          clearMaxPrice: maxCents == null,
                        );
                      });
                      Navigator.pop(sheetContext);
                    },
                    child: const Text('Aplicar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    minCtrl.dispose();
    maxCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final listingsAsync = ref.watch(marketplaceListings(_filter));
    final hasPriceFilter =
        _filter.minPriceCents != null || _filter.maxPriceCents != null;

    return RefreshIndicator(
      onRefresh: () async {
        ref.read(marketplaceRevision.notifier).bump();
        await ref.read(marketplaceListings(_filter).future);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => context.push('/marketplace/nuevo'),
                  icon: const Icon(Icons.add),
                  label: const Text('Publicar'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.push('/marketplace/mios'),
                  icon: const Icon(Icons.inventory_2_outlined),
                  label: const Text('Mis publicaciones'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _applySearch(),
            decoration: InputDecoration(
              labelText: 'Buscar artículos',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isEmpty
                  ? IconButton(
                      tooltip: 'Buscar',
                      icon: const Icon(Icons.arrow_forward),
                      onPressed: _applySearch,
                    )
                  : IconButton(
                      tooltip: 'Limpiar búsqueda',
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        _applySearch();
                      },
                    ),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final status in [
                  MarketplaceStatusFilter.available,
                  MarketplaceStatusFilter.reserved,
                  MarketplaceStatusFilter.active,
                  MarketplaceStatusFilter.sold,
                  MarketplaceStatusFilter.all,
                ]) ...[
                  ChoiceChip(
                    label: Text(status.label),
                    selected: _filter.status == status,
                    onSelected: (_) => setState(
                      () => _filter = _filter.copyWith(status: status),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                FilterChip(
                  label: Text(hasPriceFilter ? 'Precio activo' : 'Precio'),
                  selected: hasPriceFilter,
                  onSelected: (_) => _openPriceSheet(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: DropdownButton<MarketplaceSort>(
              value: _filter.sort,
              underline: const SizedBox.shrink(),
              items: [
                for (final sort in MarketplaceSort.values)
                  DropdownMenuItem(value: sort, child: Text(sort.label)),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => _filter = _filter.copyWith(sort: value));
              },
            ),
          ),
          const SizedBox(height: 8),
          listingsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, _) => FeatureState(
              'No pudimos cargar el Marketplace',
              'Revisa tu conexión e inténtalo de nuevo.',
              onRetry: () => ref.invalidate(marketplaceListings(_filter)),
            ),
            data: (items) {
              if (items.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: FeatureState(
                    'No hay artículos para mostrar',
                    'Prueba con otros filtros o publica el primer artículo.',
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
