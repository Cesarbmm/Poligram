import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../../app/theme/poligram_theme.dart';
import '../../domain/repositories/feed_repository.dart';
import '../providers/feed.dart';

class ActivityBar extends ConsumerStatefulWidget {
  const ActivityBar(this.id, {required this.detail, super.key});
  final String id;
  final bool detail;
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
        message.clear();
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
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  PopupMenuButton<String>(
                    tooltip: 'Reaccionar',
                    enabled: !busy,
                    onSelected: (value) => send(PostAction.reaction, value),
                    itemBuilder: (_) => [
                      for (final reaction in Reaction.values)
                        PopupMenuItem(
                          value: reaction.name,
                          child: Text(reaction.label),
                        ),
                      if (data.mine != null)
                        const PopupMenuItem(
                          value: '',
                          child: Text('Quitar reacción'),
                        ),
                    ],
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            data.mine == null
                                ? Icons.favorite_border
                                : Icons.favorite,
                          ),
                          const SizedBox(width: Space.sm),
                          Text(
                            '${data.mine?.label ?? "Reaccionar"} · ${data.reactions}',
                          ),
                        ],
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: widget.detail
                        ? () {
                            ref.invalidate(comments(key));
                            ref.invalidate(activity(id));
                          }
                        : () => context.push('/publicaciones/$id'),
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: Text('${data.comments} comentarios'),
                  ),
                  IconButton(
                    tooltip: data.saved ? 'Quitar de guardados' : 'Guardar',
                    onPressed: busy
                        ? null
                        : () => send(PostAction.save, (!data.saved).toString()),
                    icon: Icon(
                      data.saved ? Icons.bookmark : Icons.bookmark_border,
                    ),
                  ),
                ],
              ),
              if (widget.detail) ...[
                const Divider(),
                TextField(
                  controller: message,
                  maxLength: 2000,
                  maxLines: 4,
                  minLines: 1,
                  readOnly: busy,
                  decoration: InputDecoration(
                    labelText: 'Escribe un comentario',
                    suffixIcon: IconButton(
                      tooltip: 'Enviar comentario',
                      onPressed: busy
                          ? null
                          : () => send(PostAction.comment, message.text),
                      icon: const Icon(Icons.send_outlined),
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
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                '${item.author} · ${MaterialLocalizations.of(context).formatShortDate(tz.TZDateTime.from(item.createdAt, tz.getLocation("America/Guayaquil")))}',
                              ),
                              subtitle: Text(item.text),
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
