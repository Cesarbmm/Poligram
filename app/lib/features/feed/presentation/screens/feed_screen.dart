import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../../app/theme/poligram_theme.dart';
import '../../../../shared/widgets/ui.dart';
import '../../domain/repositories/feed_repository.dart';
import '../providers/feed.dart';
import 'activity.dart';

class FeedScreen extends ConsumerWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final section = ref.watch(feedSection);
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final value in FeedSection.values)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(value.label),
                    selected: value == section,
                    onSelected: (_) =>
                        ref.read(feedSection.notifier).select(value),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: ref
              .watch(feed)
              .when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => FeatureState(
                  'No pudimos cargar Inicio',
                  'Revisa tu conexión.',
                  onRetry: () => ref.invalidate(feed),
                ),
                data: (posts) => RefreshIndicator(
                  onRefresh: () {
                    ref.invalidate(activity);
                    return ref.refresh(feed.future);
                  },
                  child: posts.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            FeatureState(
                              switch (section) {
                                FeedSection.recommended =>
                                  'Tu inicio está vacío',
                                FeedSection.friends =>
                                  'Sin publicaciones de amigos',
                                FeedSection.saved => 'Aún no tienes guardados',
                              },
                              'Las publicaciones que puedas ver aparecerán aquí.',
                              icon: Icons.dynamic_feed_outlined,
                            ),
                          ],
                        )
                      : _Pages(posts, key: ObjectKey(posts)),
                ),
              ),
        ),
      ],
    );
  }
}

class _Pages extends ConsumerStatefulWidget {
  const _Pages(this.initial, {super.key});
  final List<FeedPost> initial;
  @override
  ConsumerState<_Pages> createState() => _PagesState();
}

class _PagesState extends ConsumerState<_Pages> {
  late final posts = [...widget.initial];
  late int offset = posts.length;
  late bool more = offset == pageSize;
  bool loading = false;
  bool failed = false;
  Future<void> load() async {
    if (loading) return;
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final batch = await ref.refresh(
        nextPage((offset: offset, snapshot: posts.first.snapshot)).future,
      );
      if (!mounted) return;
      final ids = posts.map((p) => p.id).toSet();
      posts.addAll(batch.where((p) => ids.add(p.id)));
      offset += batch.length;
      more = batch.length == pageSize;
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListView.separated(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.all(Space.lg),
    itemCount: posts.length + (more ? 1 : 0),
    separatorBuilder: (_, _) => const SizedBox(height: Space.md),
    itemBuilder: (_, index) => index < posts.length
        ? PostCard(posts[index], openable: true)
        : loading
        ? const LinearProgressIndicator()
        : OutlinedButton(
            onPressed: load,
            child: Text(failed ? 'Reintentar' : 'Ver más'),
          ),
  );
}

class PostDetailScreen extends ConsumerWidget {
  const PostDetailScreen(this.postId, {super.key});
  final String postId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(postDetails(postId))
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => FeatureState(
          'Publicación no disponible',
          'Revisa tu conexión.',
          onRetry: () => ref.invalidate(postDetails(postId)),
        ),
        data: (post) => post == null
            ? const FeatureState(
                'Publicación no disponible',
                'No tienes acceso a esta publicación.',
              )
            : ListView(
                padding: const EdgeInsets.all(Space.lg),
                children: [PostCard(post)],
              ),
      );
}

String _eventTime(BuildContext context, DateTime value) {
  final date = tz.TZDateTime.from(value, tz.getLocation('America/Guayaquil'));
  return '${MaterialLocalizations.of(context).formatShortDate(date)} · ${TimeOfDay.fromDateTime(date).format(context)}';
}

class PostCard extends ConsumerWidget {
  const PostCard(this.post, {this.openable = false, super.key});
  final FeedPost post;
  final bool openable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final date = tz.TZDateTime.from(
      post.publishedAt,
      tz.getLocation('America/Guayaquil'),
    );
    final localizations = MaterialLocalizations.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Space.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: StudentAvatar(post.author),
              title: Text(post.author, style: theme.textTheme.titleMedium),
              subtitle: Text(
                '${localizations.formatShortDate(date)} · ${post.audience.label}',
              ),
              visualDensity: VisualDensity.standard,
              onTap: () => context.push('/personas/${post.authorId}'),
            ),
            const SizedBox(height: Space.sm),
            if (post.body.isNotEmpty)
              Text(post.body, style: theme.textTheme.bodyLarge),
            if (post.tags.isNotEmpty)
              Wrap(
                spacing: Space.sm,
                children: [for (final tag in post.tags) Chip(label: Text(tag))],
              ),
            if (post.photoPath case final path?) ...[
              const SizedBox(height: Space.md),
              ref
                  .watch(postPhoto(path))
                  .when(
                    loading: () => const LinearProgressIndicator(),
                    error: (_, _) => TextButton.icon(
                      onPressed: () => ref.invalidate(postPhoto(path)),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Volver a cargar foto'),
                    ),
                    data: (uri) => ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        uri.toString(),
                        fit: BoxFit.cover,
                        width: double.infinity,
                        semanticLabel: 'Foto de la publicación',
                        errorBuilder: (_, _, _) => TextButton(
                          onPressed: () => ref.invalidate(postPhoto(path)),
                          child: const Text('Volver a cargar foto'),
                        ),
                      ),
                    ),
                  ),
            ],
            if (post.event case final event?)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(event.title),
                subtitle: Text(
                  '${event.location} · ${_eventTime(context, event.startsAt)}',
                ),
              ),
            if (post.eventId case final id?)
              TextButton.icon(
                onPressed: () => context.push('/eventos/$id'),
                icon: const Icon(Icons.event_outlined),
                label: const Text('Ver evento'),
              ),
            ActivityBar(post.id, detail: !openable, key: ValueKey(post.id)),
            if (openable)
              TextButton(
                onPressed: () => context.push('/publicaciones/${post.id}'),
                child: const Text('Ver publicación'),
              ),
          ],
        ),
      ),
    );
  }
}
