import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/poligram_theme.dart';
import '../../../../shared/widgets/page_controls.dart';
import '../../../../shared/widgets/ui.dart';
import '../../domain/repositories/community_repository.dart';
import '../providers/communities.dart';
import '../widgets/community_labels.dart';

class CommunityScreen extends ConsumerStatefulWidget {
  const CommunityScreen({super.key});

  @override
  ConsumerState<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends ConsumerState<CommunityScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  CommunityKind? _kind;
  bool _onlyMine = false;
  String _query = '';
  int _offset = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() {
        _query = value.trim();
        _offset = 0;
      });
    });
  }

  void _applySearch(String value) {
    _debounce?.cancel();
    setState(() {
      _query = value.trim();
      _offset = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final key = (
      kind: _kind,
      query: _query,
      onlyMine: _onlyMine,
      offset: _offset,
    );
    final directory = ref.watch(communitiesDirectory(key));

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: FeedStyle.maxWidth),
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(communitiesDirectory(key).future),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(Space.lg),
            children: [
              Card(
                child: ListTile(
                  title: const Text('Marketplace'),
                  subtitle: const Text('Compra y venta entre estudiantes EPN'),
                  leading: Icon(
                    Icons.storefront_outlined,
                    color: colors.primary,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/marketplace'),
                ),
              ),
              const SizedBox(height: Space.md),
              Wrap(
                spacing: Space.sm,
                runSpacing: Space.sm,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Comunidades', style: theme.textTheme.headlineSmall),
                  FilledButton.icon(
                    onPressed: () => context.push('/comunidades/nueva'),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Nueva'),
                  ),
                ],
              ),
              const SizedBox(height: Space.md),
              TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                onChanged: _onSearchChanged,
                onSubmitted: _applySearch,
                decoration: InputDecoration(
                  labelText: 'Buscar comunidad',
                  hintText: 'Nombre o descripción',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Limpiar búsqueda',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _search.clear();
                            _applySearch('');
                          },
                        ),
                ),
              ),
              const SizedBox(height: Space.md),
              Wrap(
                spacing: Space.sm,
                runSpacing: Space.xs,
                children: [
                  FilterChip(
                    label: const Text('Todas'),
                    selected: _kind == null && !_onlyMine,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) => setState(() {
                      _kind = null;
                      _onlyMine = false;
                      _offset = 0;
                    }),
                  ),
                  FilterChip(
                    label: const Text('Mis comunidades'),
                    selected: _onlyMine,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (selected) => setState(() {
                      _onlyMine = selected;
                      _offset = 0;
                    }),
                  ),
                  for (final kind in CommunityKind.values)
                    FilterChip(
                      avatar: Icon(communityKindIcon(kind), size: 18),
                      label: Text(communityKindLabel(kind)),
                      selected: _kind == kind,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onSelected: (selected) => setState(() {
                        _kind = selected ? kind : null;
                        _offset = 0;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: Space.lg),
              directory.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: Space.xl),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (_, _) => FeatureState(
                  'No pudimos cargar las comunidades',
                  'Verifica tu conexión e inténtalo nuevamente.',
                  icon: Icons.groups_outlined,
                  onRetry: () => ref.invalidate(communitiesDirectory(key)),
                ),
                data: (items) {
                  final hasNext = items.length > communityPageSize;
                  final page = hasNext
                      ? items.sublist(0, communityPageSize)
                      : items;
                  if (page.isEmpty) {
                    return FeatureState(
                      _onlyMine
                          ? 'Aún no perteneces a comunidades'
                          : 'Sin comunidades para mostrar',
                      _query.isNotEmpty || _kind != null
                          ? 'Prueba con otro filtro o búsqueda.'
                          : 'Crea la primera comunidad para tu grupo.',
                      icon: Icons.groups_outlined,
                    );
                  }
                  return Column(
                    children: [
                      for (final (index, item) in page.indexed) ...[
                        if (index > 0) const SizedBox(height: Space.md),
                        _CommunityCard(
                          item,
                          onTap: () => context.push('/comunidades/${item.id}'),
                        ),
                      ],
                      PageControls(
                        previous: _offset == 0
                            ? null
                            : () => setState(
                                () => _offset = (_offset - communityPageSize)
                                    .clamp(0, _offset),
                              ),
                        next: !hasNext
                            ? null
                            : () =>
                                  setState(() => _offset += communityPageSize),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CommunityCard extends StatelessWidget {
  const _CommunityCard(this.item, {required this.onTap});
  final CommunityItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Space.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    backgroundColor: colors.primaryContainer,
                    foregroundColor: colors.onPrimaryContainer,
                    child: Icon(communityKindIcon(item.kind)),
                  ),
                  const SizedBox(width: Space.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.name, style: theme.textTheme.titleMedium),
                        const SizedBox(height: Space.xs),
                        Text(
                          communityKindLabel(item.kind),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              if (item.description.isNotEmpty) ...[
                const SizedBox(height: Space.sm),
                Text(
                  item.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: Space.md),
              Wrap(
                spacing: Space.sm,
                runSpacing: Space.xs,
                children: [
                  _MetaPill(
                    icon: item.visibility == CommunityVisibility.institution
                        ? Icons.public_outlined
                        : Icons.lock_outline,
                    label: communityVisibilityLabel(item.visibility),
                  ),
                  if (item.viewerRole case final role?)
                    _MetaPill(
                      icon: Icons.verified_user_outlined,
                      label: membershipRoleLabel(role),
                      highlight: true,
                    ),
                  _MetaPill(
                    icon: Icons.people_outline,
                    label:
                        '${item.memberCount} ${item.memberCount == 1 ? 'miembro' : 'miembros'}',
                  ),
                  if (item.upcomingEventsCount > 0)
                    _MetaPill(
                      icon: Icons.event_outlined,
                      label:
                          '${item.upcomingEventsCount} ${item.upcomingEventsCount == 1 ? 'evento' : 'eventos'}',
                    ),
                  if (item.activeListingsCount > 0)
                    _MetaPill(
                      icon: Icons.storefront_outlined,
                      label:
                          '${item.activeListingsCount} ${item.activeListingsCount == 1 ? 'artículo' : 'artículos'}',
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.icon,
    required this.label,
    this.highlight = false,
  });
  final IconData icon;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bg = highlight ? colors.primaryContainer : colors.surfaceContainer;
    final fg = highlight ? colors.onPrimaryContainer : colors.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.sm,
        vertical: Space.xs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: Space.xs),
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}
