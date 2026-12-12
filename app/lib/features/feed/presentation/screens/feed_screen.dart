import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../../app/theme/poligram_theme.dart';
import '../../../../shared/widgets/ui.dart';
import '../../domain/repositories/feed_repository.dart';
import '../providers/feed.dart';

class FeedScreen extends ConsumerWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(feed)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => FeatureState(
          'No pudimos cargar Inicio',
          'Revisa tu conexión.',
          onRetry: () => ref.invalidate(feed),
        ),
        data: (posts) => posts.isEmpty
            ? const FeatureState(
                'Tu inicio está vacío',
                'Las publicaciones que puedas ver aparecerán aquí.',
                icon: Icons.dynamic_feed_outlined,
              )
            : RefreshIndicator(
                onRefresh: () => ref.refresh(feed.future),
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(Space.lg),
                  itemCount: posts.length,
                  separatorBuilder: (_, _) => const SizedBox(height: Space.md),
                  itemBuilder: (context, index) =>
                      PostCard(posts[index], openable: true),
                ),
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
              subtitle: Text(localizations.formatShortDate(date)),
              visualDensity: VisualDensity.standard,
              onTap: () => context.push('/personas/${post.authorId}'),
            ),
            const SizedBox(height: Space.sm),
            Text(post.body, style: theme.textTheme.bodyLarge),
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
            if (post.eventId case final id?)
              TextButton.icon(
                onPressed: () => context.push('/eventos/$id'),
                icon: const Icon(Icons.event_outlined),
                label: const Text('Ver evento'),
              ),
            if (openable && post.eventId == null)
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
