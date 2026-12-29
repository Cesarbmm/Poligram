import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../../app/theme/poligram_theme.dart';
import '../../../../shared/widgets/ui.dart';
import '../../domain/repositories/feed_repository.dart';
import '../providers/feed.dart';
import '../../../auth/presentation/providers/account.dart';
import 'event_screen.dart';
import 'post_editor.dart';
import 'activity.dart';
import 'feed_surface.dart';
import 'listing_card.dart';

class FeedScreen extends ConsumerWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final section = ref.watch(feedSection);
    return FeedSurface(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.md,
              Space.xs,
              Space.md,
              Space.sm,
            ),
            child: _Sections(
              section,
              onSelect: ref.read(feedSection.notifier).select,
            ),
          ),
          Expanded(
            child: ref
                .watch(feed)
                .when(
                  loading: () => const Center(
                    child: CircularProgressIndicator(
                      semanticsLabel: 'Cargando publicaciones',
                    ),
                  ),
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
                            children: [_EmptyFeed(section)],
                          )
                        : _Pages(posts, key: ObjectKey(posts)),
                  ),
                ),
          ),
        ],
      ),
    );
  }
}

class _Sections extends StatelessWidget {
  const _Sections(this.section, {required this.onSelect});
  final FeedSection section;
  final ValueChanged<FeedSection> onSelect;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final scroll =
            box.maxWidth <
            360 * MediaQuery.textScalerOf(context).scale(14) / 14;
        Widget tab(FeedSection value) {
          final selected = section == value;
          final button = Semantics(
            selected: selected,
            button: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => onSelect(value),
              child: AnimatedContainer(
                duration: feedMotion(context),
                decoration: BoxDecoration(
                  color: selected
                      ? colors.primaryContainer
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(FeedStyle.innerRadius),
                ),
                alignment: Alignment.center,
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.md,
                  vertical: Space.sm,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      value.label,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: selected
                            ? colors.onPrimaryContainer
                            : colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: Space.xs),
                    AnimatedContainer(
                      duration: feedMotion(context),
                      height: 3,
                      width: selected ? 28 : 0,
                      decoration: BoxDecoration(
                        color: colors.primary,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          return scroll ? button : Expanded(child: button);
        }

        final tabs = Row(
          mainAxisSize: scroll ? MainAxisSize.min : MainAxisSize.max,
          children: [for (final item in FeedSection.values) tab(item)],
        );
        return DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(FeedStyle.radius),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(Space.xs),
            child: scroll
                ? SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: tabs,
                  )
                : tabs,
          ),
        );
      },
    );
  }
}

class _EmptyFeed extends StatelessWidget {
  const _EmptyFeed(this.section);
  final FeedSection section;
  @override
  Widget build(BuildContext context) {
    final (title, hint) = switch (section) {
      FeedSection.recommended => (
        'Tu inicio está vacío',
        'Comparte una idea con la comunidad de la EPN.',
      ),
      FeedSection.friends => (
        'Sin publicaciones de amigos',
        'Aquí aparecerá lo que compartan tus amigos contigo.',
      ),
      FeedSection.saved => (
        'Aún no tienes guardados',
        'Toca el marcador de una publicación para volver a leerla aquí.',
      ),
    };
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(Space.xxl),
      child: Column(
        children: [
          Image.asset(
            'assets/mascot/rest.png',
            height: 108,
            excludeFromSemantics: true,
          ),
          const SizedBox(height: Space.lg),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: Space.sm),
          Text(
            hint,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (section == FeedSection.recommended) ...[
            const SizedBox(height: Space.lg),
            FilledButton(
              onPressed: () => context.go('/crear'),
              child: const Text('Crear publicación'),
            ),
          ],
        ],
      ),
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
    padding: const EdgeInsets.fromLTRB(Space.md, Space.xs, Space.md, Space.lg),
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
  Widget build(BuildContext context, WidgetRef ref) => FeedSurface(
    child: ref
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
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [PostCard(post)],
                ),
        ),
  );
}

String _postDate(MaterialLocalizations l, DateTime date) {
  final age = DateTime.now().difference(date);
  if (!age.isNegative && age.inMinutes < 1) return 'Ahora';
  if (!age.isNegative && age.inHours < 1) return 'Hace ${age.inMinutes} min';
  if (!age.isNegative && age.inDays < 1) return 'Hace ${age.inHours} h';
  return l.formatShortDate(date);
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
    final own =
        ref.watch(account.select((a) => a.value?.profile?.id)) == post.authorId;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Space.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => context.push('/personas/${post.authorId}'),
                    borderRadius: BorderRadius.circular(12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(
                        children: [
                          StudentAvatar(post.author),
                          const SizedBox(width: Space.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  post.author,
                                  style: theme.textTheme.titleMedium,
                                ),
                                const SizedBox(height: Space.xs),
                                DefaultTextStyle(
                                  style: theme.textTheme.bodySmall!.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                  child: Wrap(
                                    spacing: Space.sm,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(_postDate(localizations, date)),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            audienceIcon(post.audience),
                                            size: 16,
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                          const SizedBox(width: Space.xs),
                                          Flexible(
                                            child: Text(post.audience.label),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (own)
                  IconButton(
                    tooltip: 'Editar publicación',
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => PostEditor(post),
                    ),
                    icon: const Icon(Icons.more_horiz_rounded),
                  ),
              ],
            ),
            const SizedBox(height: Space.md),
            Semantics(
              button: openable,
              label: openable ? 'Ver publicación' : null,
              child: InkWell(
                onTap: openable
                    ? () => context.push('/publicaciones/${post.id}')
                    : null,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(minHeight: 48),
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (post.body.isNotEmpty)
                        Text(
                          post.body,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            height: 1.45,
                          ),
                        ),
                      if (post.photoPath case final path?) ...[
                        const SizedBox(height: Space.md),
                        ref
                            .watch(postPhoto(path))
                            .when(
                              loading: () => const LinearProgressIndicator(),
                              error: (_, _) => TextButton.icon(
                                onPressed: () =>
                                    ref.invalidate(postPhoto(path)),
                                icon: const Icon(Icons.refresh),
                                label: const Text('Volver a cargar foto'),
                              ),
                              data: (uri) => ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  FeedStyle.innerRadius,
                                ),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxHeight: 360,
                                  ),
                                  child: Image.network(
                                    uri.toString(),
                                    fit: BoxFit.contain,
                                    width: double.infinity,
                                    semanticLabel: 'Foto de la publicación',
                                    errorBuilder: (_, _, _) => TextButton(
                                      onPressed: () =>
                                          ref.invalidate(postPhoto(path)),
                                      child: const Text('Volver a cargar foto'),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                      ],
                      if (post.tags.isNotEmpty) ...[
                        const SizedBox(height: Space.sm),
                        Wrap(
                          spacing: Space.md,
                          runSpacing: Space.xs,
                          children: [
                            for (final tag in post.tags)
                              Text(
                                '#$tag',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            if (post.event case final event?) ...[
              const SizedBox(height: Space.md),
              EventBanner(
                event,
                onTap: () => context.push('/eventos/${event.id}'),
              ),
            ] else if (post.eventId case final id?)
              TextButton.icon(
                onPressed: () => context.push('/eventos/$id'),
                icon: const Icon(Icons.event_outlined),
                label: const Text('Ver evento'),
              ),
            if (post.listing case final listing?) ...[
              const SizedBox(height: Space.md),
              ListingCard(
                listing,
                onTap: () => context.push('/marketplace/${listing.id}'),
              ),
            ],
            const SizedBox(height: Space.sm),
            ActivityBar(
              post.id,
              detail: !openable,
              postBody: post.body,
              key: ValueKey(post.id),
            ),
          ],
        ),
      ),
    );
  }
}
