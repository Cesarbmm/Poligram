import 'package:flutter/semantics.dart' show SemanticsService;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../../app/theme/poligram_theme.dart';
import '../../../../shared/widgets/ui.dart';
import '../../domain/repositories/feed_repository.dart';
import '../providers/feed.dart';
import 'feed_surface.dart';
import 'poll_panel.dart';

IconData _symbol(Reaction? reaction) => switch (reaction) {
  Reaction.like => Icons.favorite_rounded,
  Reaction.celebrate => Icons.celebration_rounded,
  Reaction.support => Icons.volunteer_activism_rounded,
  null => Icons.favorite_border_rounded,
};

class ActivityBar extends ConsumerStatefulWidget {
  const ActivityBar(this.id, {required this.detail, this.postBody, super.key});
  final String id;
  final bool detail;
  final String? postBody;
  @override
  ConsumerState<ActivityBar> createState() => _ActivityBarState();
}

class _ActivityBarState extends ConsumerState<ActivityBar> {
  final message = TextEditingController();
  int limit = 20;
  @override
  void dispose() {
    message.dispose();
    super.dispose();
  }

  Future<void> send(PostAction action, String value) async {
    try {
      if (await ref.read(interaction(widget.id).notifier).send(action, value) &&
          mounted &&
          action == PostAction.comment) {
        FocusScope.of(context).unfocus();
        message.clear();
        SemanticsService.sendAnnouncement(
          View.of(context),
          'Comentario publicado',
          Directionality.of(context),
        );
        setState(() => limit = 20);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo guardar el cambio. Inténtalo de nuevo.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final id = widget.id;
    final busy = ref.watch(interaction(id));
    final key = (id: id, limit: limit);
    return ref
        .watch(activity(id))
        .when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => TextButton(
            onPressed: () => ref.invalidate(activity(id)),
            child: const Text('Reintentar interacciones'),
          ),
          data: (data) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (data.poll case final poll?)
                PollPanel(
                  poll: poll,
                  showQuestion: widget.postBody != poll.question,
                  busy: busy,
                  onVote: (id) => send(PostAction.vote, id),
                ),
              const Divider(height: 1),
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: Space.md,
                      children: [
                        PopupMenuButton<String>(
                          tooltip: 'Reaccionar',
                          enabled: !busy,
                          onSelected: (value) =>
                              send(PostAction.reaction, value),
                          itemBuilder: (_) => [
                            for (final reaction in Reaction.values)
                              PopupMenuItem(
                                value: reaction.name,
                                child: Row(
                                  children: [
                                    Icon(
                                      _symbol(reaction),
                                      color: colors.primary,
                                    ),
                                    const SizedBox(width: Space.sm),
                                    Flexible(child: Text(reaction.label)),
                                    if (data.mine == reaction)
                                      const Icon(Icons.check_rounded),
                                  ],
                                ),
                              ),
                            if (data.mine != null)
                              const PopupMenuItem(
                                value: '',
                                child: Text('Quitar reacción'),
                              ),
                          ],
                          child: _Count(
                            icon: _symbol(data.mine),
                            count: data.reactions,
                            label: data.mine?.label ?? 'Reacciones',
                            selected: data.mine != null,
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: widget.detail
                              ? () {
                                  ref.invalidate(comments(key));
                                  ref.invalidate(activity(id));
                                }
                              : () => context.push('/publicaciones/$id'),
                          child: Tooltip(
                            message: widget.detail
                                ? 'Actualizar comentarios'
                                : 'Ver comentarios',
                            child: _Count(
                              icon: Icons.chat_bubble_outline_rounded,
                              count: data.comments,
                              label: 'Comentarios',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: data.saved ? 'Quitar de guardados' : 'Guardar',
                    isSelected: data.saved,
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      foregroundColor: data.saved
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                    onPressed: busy
                        ? null
                        : () => send(PostAction.save, (!data.saved).toString()),
                    icon: AnimatedSwitcher(
                      duration: feedMotion(context),
                      child: Icon(
                        data.saved
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        key: ValueKey(data.saved),
                      ),
                    ),
                  ),
                ],
              ),
              if (busy)
                const LinearProgressIndicator(
                  semanticsLabel: 'Guardando cambio',
                ),
              if (widget.detail) ...[
                const SizedBox(height: Space.md),
                Text('Comentarios', style: theme.textTheme.titleLarge),
                const SizedBox(height: Space.md),
                TextField(
                  controller: message,
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: 2000,
                  maxLines: 4,
                  minLines: 1,
                  readOnly: busy,
                  scrollPadding: const EdgeInsets.all(Space.xl),
                  decoration: InputDecoration(
                    hintText: 'Escribe un comentario',
                    hintMaxLines: 3,
                    suffixIcon: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: message,
                      builder: (_, value, _) => IconButton(
                        tooltip: 'Enviar comentario',
                        onPressed: busy || value.text.trim().isEmpty
                            ? null
                            : () => send(PostAction.comment, value.text),
                        icon: const Icon(Icons.send_rounded),
                      ),
                    ),
                  ),
                ),
                ref
                    .watch(comments(key))
                    .when(
                      loading: () => const LinearProgressIndicator(),
                      error: (_, _) => TextButton(
                        onPressed: () => ref.invalidate(comments(key)),
                        child: const Text('Reintentar comentarios'),
                      ),
                      data: (items) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (items.isEmpty)
                            const Text('Sé la primera persona en comentar.'),
                          for (final item in items)
                            Padding(
                              padding: const EdgeInsets.only(bottom: Space.lg),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  StudentAvatar(item.author),
                                  const SizedBox(width: Space.md),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Wrap(
                                          spacing: Space.sm,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            Text(
                                              item.author,
                                              style:
                                                  theme.textTheme.titleMedium,
                                            ),
                                            Text(
                                              MaterialLocalizations.of(context)
                                                  .formatShortDate(
                                                    tz.TZDateTime.from(
                                                      item.createdAt,
                                                      tz.getLocation(
                                                        'America/Guayaquil',
                                                      ),
                                                    ),
                                                  ),
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                    color:
                                                        colors.onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: Space.xs),
                                        Text(
                                          item.text,
                                          style: theme.textTheme.bodyMedium,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (items.length < data.comments &&
                              items.length == limit)
                            TextButton(
                              onPressed: () => setState(() => limit += 20),
                              child: const Text('Más comentarios'),
                            ),
                        ],
                      ),
                    ),
              ],
            ],
          ),
        );
  }
}

class _Count extends StatelessWidget {
  const _Count({
    required this.icon,
    required this.count,
    required this.label,
    this.selected = false,
  });
  final IconData icon;
  final int count;
  final String label;
  final bool selected;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    return Semantics(
      label: '$label, $count',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSwitcher(
              duration: feedMotion(context),
              child: Icon(icon, key: ValueKey(icon), color: ink, size: 22),
            ),
            const SizedBox(width: Space.sm),
            Flexible(
              child: Text(
                '$count',
                style: theme.textTheme.labelLarge?.copyWith(color: ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
