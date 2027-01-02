import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/poligram_theme.dart';
import '../../../../shared/widgets/ui.dart';
import '../../../feed/presentation/screens/event_screen.dart';
import '../../../feed/presentation/screens/feed_surface.dart';
import '../../domain/repositories/community_repository.dart';
import '../../domain/repositories/event_management_repository.dart';
import '../providers/events.dart';
import '../widgets/event_cover_image.dart';

class MyEventsScreen extends ConsumerStatefulWidget {
  const MyEventsScreen({super.key});

  @override
  ConsumerState<MyEventsScreen> createState() => _MyEventsScreenState();
}

class _MyEventsScreenState extends ConsumerState<MyEventsScreen> {
  MyEventsScope scope = MyEventsScope.upcoming;
  int limit = 20;

  @override
  Widget build(BuildContext context) {
    final query = (scope: scope, offset: 0, limit: limit);
    final theme = Theme.of(context);
    return FeedSurface(
      child: RefreshIndicator(
        onRefresh: () => ref.refresh(myEvents(query).future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(Space.lg),
          children: [
            Text('Mis planes', style: theme.textTheme.headlineSmall),
            const SizedBox(height: Space.sm),
            Wrap(
              spacing: Space.sm,
              runSpacing: Space.xs,
              children: [
                for (final option in MyEventsScope.values)
                  FilterChip(
                    label: Text(option.label),
                    selected: scope == option,
                    onSelected: (_) => setState(() {
                      scope = option;
                      limit = 20;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: Space.md),
            ref
                .watch(myEvents(query))
                .when(
                  loading: () => const Center(
                    child: Padding(
                      padding: EdgeInsets.all(Space.xl),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                  error: (_, _) => FeatureState(
                    'No se pudieron cargar tus planes',
                    'Revisa tu conexión e inténtalo de nuevo.',
                    onRetry: () => ref.invalidate(myEvents(query)),
                  ),
                  data: (items) {
                    if (items.isEmpty) {
                      return Column(
                        children: [
                          FeatureState(
                            switch (scope) {
                              MyEventsScope.upcoming =>
                                'Aún no tienes próximos eventos',
                              MyEventsScope.organized =>
                                'Aún no organizas eventos',
                              MyEventsScope.past => 'No tienes eventos pasados',
                            },
                            switch (scope) {
                              MyEventsScope.upcoming => 'Confirma asistencia en eventos de tus comunidades o crea uno.',
                              MyEventsScope.organized =>
                                'Publica un encuentro para tu comunidad.',
                              MyEventsScope.past =>
                                'Aquí verás eventos finalizados o cancelados.',
                            },
                          ),
                          if (scope != MyEventsScope.past)
                            FilledButton.icon(
                              onPressed: () => context.push('/crear/evento'),
                              icon: const Icon(Icons.event_available_outlined),
                              label: const Text('Crear evento'),
                            ),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        for (final item in items) ...[
                          _MyEventCard(item),
                          const SizedBox(height: Space.md),
                        ],
                        if (items.length >= limit)
                          OutlinedButton(
                            onPressed: () => setState(() => limit += 20),
                            child: const Text('Cargar más'),
                          ),
                      ],
                    );
                  },
                ),
          ],
        ),
      ),
    );
  }
}

class _MyEventCard extends StatelessWidget {
  const _MyEventCard(this.item);
  final MyEventItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final e = item.event;
    final tone = eventBannerTone(eventVisualKind(e.title, e.location));
    final placeholder = ColoredBox(
      color: tone.start,
      child: Center(child: Icon(tone.icon, color: tone.accent, size: 32)),
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/eventos/${e.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 92,
              width: double.infinity,
              child: item.photoPath == null
                  ? placeholder
                  : EventCoverImage(
                      path: item.photoPath!,
                      label: 'Portada de ${e.title}',
                      placeholder: placeholder,
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(Space.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: Space.xs,
                    runSpacing: Space.xs,
                    children: [
                      if (e.status != EventStatus.scheduled)
                        Chip(label: Text(eventStatusLabel(e.status))),
                      if (item.isOrganizer)
                        const Chip(label: Text('Organizas')),
                      if (item.joined) const Chip(label: Text('Confirmado')),
                    ],
                  ),
                  Text(e.title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: Space.xs),
                  Text(
                    item.communityName,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: Space.xs),
                  Text(
                    eventDate(context, e.startsAt),
                    style: theme.textTheme.bodyMedium,
                  ),
                  Text(e.location, style: theme.textTheme.bodySmall),
                  const SizedBox(height: Space.xs),
                  Text(
                    e.capacity == null
                        ? '${item.participants} asistentes visibles'
                        : '${item.seatsTaken}/${e.capacity} cupos ocupados',
                    style: theme.textTheme.labelMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
