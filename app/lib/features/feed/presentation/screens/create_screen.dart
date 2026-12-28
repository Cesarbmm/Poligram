import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/poligram_theme.dart';
import '../../../auth/presentation/providers/account.dart';
import '../../domain/repositories/feed_repository.dart';
import '../providers/feed.dart';

class CreateScreen extends ConsumerStatefulWidget {
  const CreateScreen({super.key});
  @override
  ConsumerState<CreateScreen> createState() => _CreateScreenState();
}

class _CreateScreenState extends ConsumerState<CreateScreen> {
  final body = TextEditingController();
  Audience audience = Audience.institution;
  String? community;
  final tags = <String>{};
  bool showTags = false;
  String? error;
  @override
  void dispose() {
    body.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final draft = Draft(body.text, audience, tags, communityId: community);
    setState(() => error = draft.error);
    if (error != null) return;
    try {
      final id = await ref.read(publisher.notifier).send(draft);
      if (!mounted || id == null) return;
      setState(() {
        body.clear();
        audience = Audience.institution;
        community = null;
        tags.clear();
        showTags = false;
      });
      context.go('/inicio');
      context.push('/publicaciones/$id');
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'No se pudo publicar. Revisa tu conexión y la audiencia e inténtalo de nuevo.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sending = ref.watch(publisher);
    final theme = Theme.of(context);
    return AbsorbPointer(
      absorbing: sending,
      child: ListView(
        padding: const EdgeInsets.all(Space.lg),
        children: [
          Text('Creación de publicaciones', style: theme.textTheme.titleLarge),
          const SizedBox(height: Space.lg),
          TextField(
            controller: body,
            maxLength: 5000,
            minLines: 3,
            maxLines: 7,
            readOnly: sending,
            decoration: const InputDecoration(
              labelText: '¿Qué quieres compartir?',
              alignLabelWithHint: true,
            ),
          ),
          Text(
            '¿Quién puede ver la publicación?',
            style: theme.textTheme.titleMedium,
          ),
          Wrap(
            spacing: Space.sm,
            children: [
              for (final option in Audience.values)
                ChoiceChip(
                  label: Text(option.label),
                  selected: audience == option,
                  onSelected: (_) => setState(() {
                    audience = option;
                    community = null;
                  }),
                ),
            ],
          ),
          if (audience == Audience.community)
            ref
                .watch(memberships)
                .when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, _) => TextButton(
                    onPressed: () => ref.invalidate(memberships),
                    child: const Text('Volver a consultar comunidades'),
                  ),
                  data: (items) => items.isEmpty
                      ? const Text('Aún no perteneces a una comunidad.')
                      : Wrap(
                          spacing: Space.sm,
                          children: [
                            for (final item in items)
                              ChoiceChip(
                                label: Text(item.name),
                                selected: community == item.id,
                                onSelected: (_) =>
                                    setState(() => community = item.id),
                              ),
                          ],
                        ),
                ),
          TextButton.icon(
            onPressed: () => setState(() => showTags = !showTags),
            icon: const Icon(Icons.tag),
            label: Text('Etiquetas de interés (${tags.length})'),
          ),
          if (showTags) ...[
            const Text(
              'Ayudan a recomendar tu publicación sin cambiar quién puede verla.',
            ),
            ref
                .watch(interests)
                .when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, _) => TextButton(
                    onPressed: () => ref.invalidate(interests),
                    child: const Text('Volver a cargar etiquetas'),
                  ),
                  data: (items) => Wrap(
                    spacing: Space.sm,
                    children: [
                      for (final item in items)
                        FilterChip(
                          label: Text(item.name),
                          selected: tags.contains(item.id),
                          onSelected: (selected) => setState(() {
                            if (selected) {
                              tags.add(item.id);
                            } else {
                              tags.remove(item.id);
                            }
                          }),
                        ),
                    ],
                  ),
                ),
          ],
          if (error != null)
            Text(error!, style: TextStyle(color: theme.colorScheme.error)),
          const SizedBox(height: Space.md),
          FilledButton(
            onPressed: sending ? null : submit,
            child: Text(sending ? 'Publicando…' : 'Publicar'),
          ),
        ],
      ),
    );
  }
}
