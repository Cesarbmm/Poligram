import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/poligram_theme.dart';
import '../../../auth/presentation/providers/account.dart';
import '../../../communities/domain/repositories/community_repository.dart';
import '../../domain/repositories/feed_repository.dart';
import '../../../../shared/widgets/ui.dart';
import '../providers/feed.dart';
import 'feed_surface.dart';
import 'listing_card.dart';

class CreateScreen extends ConsumerStatefulWidget {
  const CreateScreen({super.key});
  @override
  ConsumerState<CreateScreen> createState() => _CreateScreenState();
}

class _CreateScreenState extends ConsumerState<CreateScreen> {
  final body = TextEditingController();
  final question = TextEditingController();
  Audience audience = Audience.institution;
  String? community;
  final tags = <String>{};
  PostPhoto? photo;
  ListingSummary? listing;

  Future<void> chooseListing() async {
    final chosen = await showDialog<ListingSummary>(
      context: context,
      builder: (context) => Consumer(
        builder: (context, ref, _) {
          return AlertDialog(
            title: const Text('Vincular artículo'),
            scrollable: true,
            content: SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.35,
              width: 360,
              child: ref
                  .watch(shareableListings)
                  .when(
                    loading: () => const LinearProgressIndicator(
                      semanticsLabel: 'Cargando artículos',
                    ),
                    error: (_, _) => TextButton(
                      onPressed: () => ref.invalidate(shareableListings),
                      child: const Text('Volver a consultar artículos'),
                    ),
                    data: (items) => items.isEmpty
                        ? const Text('No hay artículos disponibles.')
                        : ListView.separated(
                            shrinkWrap: true,
                            itemCount: items.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: Space.sm),
                            itemBuilder: (_, index) => ListingCard(
                              items[index],
                              onTap: () =>
                                  Navigator.of(context).pop(items[index]),
                            ),
                          ),
                  ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancelar'),
              ),
            ],
          );
        },
      ),
    );
    if (mounted && chosen != null) {
      setState(() {
        listing = chosen;
        error = null;
      });
    }
  }

  List<TextEditingController>? options;
  int durationHours = 24;
  void clearPoll({bool disposing = false}) {
    final previous = options ?? <TextEditingController>[];
    options = null;
    durationHours = 24;
    if (!disposing) question.clear();
    if (disposing) {
      for (final c in previous) {
        c.dispose();
      }
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final c in previous) {
          c.dispose();
        }
      });
    }
  }

  Future<void> choosePhoto() async {
    try {
      final result = await ref.read(publisher.notifier).choosePhoto();
      if (!mounted || result == null) return;
      setState(() {
        photo = result;
        error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              error = 'Selecciona una imagen JPEG, PNG o WebP de hasta 5 MiB.',
        );
      }
    }
  }

  bool showTags = false;
  String? error;
  @override
  void dispose() {
    body.dispose();
    question.dispose();
    clearPoll(disposing: true);
    super.dispose();
  }

  Future<void> submit() async {
    FocusScope.of(context).unfocus();
    final draft = Draft(
      body.text,
      audience,
      tags,
      communityId: community,
      photo: photo,
      listingId: listing?.id,
      poll: options == null
          ? null
          : PollDraft(
              options!.map((c) => c.text).toList(),
              durationHours,
              question: question.text,
            ),
    );
    setState(() => error = draft.error);
    if (error != null) return;
    try {
      final id = await ref.read(publisher.notifier).send(draft);
      if (!mounted || id == null) return;
      setState(() {
        body.clear();
        photo = null;
        listing = null;
        clearPoll();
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
    return FeedSurface(
      child: Builder(
        builder: (context) {
          final theme = Theme.of(context);
          final c = theme.colorScheme;
          return AbsorbPointer(
            absorbing: sending,
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(
                      Space.lg,
                      Space.sm,
                      Space.lg,
                      Space.xl,
                    ),
                    children: [
                      Text(
                        'Creación de publicaciones',
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: Space.sm),
                      Wrap(
                        spacing: Space.sm,
                        runSpacing: Space.xs,
                        children: [
                          OutlinedButton.icon(
                            onPressed: sending
                                ? null
                                : () => context.push('/crear/evento'),
                            icon: const Icon(Icons.event_available_outlined),
                            label: const Text('Crear evento'),
                          ),
                          OutlinedButton.icon(
                            onPressed: sending
                                ? null
                                : () => context.push('/mis-planes'),
                            icon: const Icon(Icons.calendar_month_outlined),
                            label: const Text('Mis planes'),
                          ),
                          if (options == null)
                            OutlinedButton.icon(
                              onPressed: () => setState(() {
                                options = [
                                  TextEditingController(),
                                  TextEditingController(),
                                ];
                                error = null;
                              }),
                              icon: const Icon(Icons.poll_outlined),
                              label: const Text('Añadir encuesta'),
                            ),
                        ],
                      ),
                      const SizedBox(height: Space.md),
                      TextField(
                        controller: body,
                        maxLength: 5000,
                        minLines: 3,
                        maxLines: 8,
                        readOnly: sending,
                        textCapitalization: TextCapitalization.sentences,
                        style: theme.textTheme.bodyLarge,
                        decoration: InputDecoration(
                          labelText: options == null
                              ? 'Tu publicación'
                              : 'Descripción (opcional)',
                          hintText: '¿Qué quieres compartir con la EPN?',
                          hintMaxLines: 3,
                          contentPadding: const EdgeInsets.all(Space.lg),
                        ),
                      ),
                      if (options != null) ...[
                        Text(
                          'Pregunta de la encuesta',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: Space.sm),
                        TextField(
                          controller: question,
                          maxLength: 300,
                          minLines: 1,
                          maxLines: 3,
                          readOnly: sending,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Pregunta',
                            hintText: '¿Qué quieres preguntar?',
                            prefixIcon: Icon(Icons.help_outline),
                          ),
                        ),
                        const SizedBox(height: Space.sm),
                        Text(
                          'Opciones de respuesta',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: Space.sm),
                        for (final (index, controller) in options!.indexed)
                          Padding(
                            padding: const EdgeInsets.only(bottom: Space.sm),
                            child: TextField(
                              key: ObjectKey(controller),
                              controller: controller,
                              maxLength: 100,
                              readOnly: sending,
                              decoration: InputDecoration(
                                labelText: 'Opción ${index + 1}',
                                suffixIcon: options!.length > 2
                                    ? IconButton(
                                        tooltip: 'Quitar opción ${index + 1}',
                                        onPressed: () {
                                          setState(
                                            () => options!.removeAt(index),
                                          );
                                          WidgetsBinding.instance
                                              .addPostFrameCallback(
                                                (_) => controller.dispose(),
                                              );
                                        },
                                        icon: const Icon(Icons.close),
                                      )
                                    : null,
                              ),
                            ),
                          ),
                        if (options!.length < 6)
                          TextButton.icon(
                            onPressed: () => setState(
                              () => options!.add(TextEditingController()),
                            ),
                            icon: const Icon(Icons.add),
                            label: const Text('Añadir opción'),
                          ),
                        Text('Duración', style: theme.textTheme.titleMedium),
                        Wrap(
                          spacing: Space.sm,
                          children: [
                            for (final hours in [24, 72, 168])
                              _Choice(
                                label:
                                    '${hours ~/ 24} ${hours == 24 ? "día" : "días"}',
                                selected: durationHours == hours,
                                onTap: () =>
                                    setState(() => durationHours = hours),
                              ),
                          ],
                        ),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              clearPoll();
                              error = null;
                            });
                          },
                          child: const Text('Quitar encuesta'),
                        ),
                      ],
                      const SizedBox(height: Space.md),
                      Text(
                        '¿Quién puede verla?',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: Space.sm),
                      LayoutBuilder(
                        builder: (context, box) {
                          final wide =
                              box.maxWidth >=
                              332 *
                                  MediaQuery.textScalerOf(context).scale(14) /
                                  14;
                          return Wrap(
                            spacing: Space.sm,
                            runSpacing: Space.xs,
                            children: [
                              for (final option in Audience.values)
                                SizedBox(
                                  width: wide
                                      ? (box.maxWidth - Space.sm) / 2
                                      : box.maxWidth,
                                  child: _Choice(
                                    label: option.label,
                                    icon: audienceIcon(option),
                                    selected: option == audience,
                                    onTap: () {
                                      if (option == audience) return;
                                      setState(() {
                                        audience = option;
                                        community = null;
                                        error = null;
                                      });
                                    },
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      if (audience == Audience.community) ...[
                        const SizedBox(height: Space.md),
                        ref
                            .watch(memberships)
                            .when(
                              loading: () => const LinearProgressIndicator(
                                semanticsLabel: 'Cargando comunidades',
                              ),
                              error: (_, _) => TextButton(
                                onPressed: () => ref.invalidate(memberships),
                                child: const Text(
                                  'Volver a consultar comunidades',
                                ),
                              ),
                              data: (items) => items.isEmpty
                                  ? const Text(
                                      'Aún no perteneces a una comunidad.',
                                    )
                                  : Wrap(
                                      spacing: Space.sm,
                                      children: [
                                        for (final item in items)
                                          _Choice(
                                            label: item.name,
                                            selected: community == item.id,
                                            onTap: () => setState(() {
                                              community = item.id;
                                              error = null;
                                            }),
                                          ),
                                      ],
                                    ),
                            ),
                      ],
                      const SizedBox(height: Space.md),
                      Semantics(
                        expanded: showTags,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => setState(() => showTags = !showTags),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 56),
                            child: Row(
                              children: [
                                Icon(Icons.tag_rounded, color: c.primary),
                                const SizedBox(width: Space.sm),
                                Expanded(
                                  child: Text(
                                    tags.isEmpty
                                        ? 'Etiquetas de interés'
                                        : 'Etiquetas de interés (${tags.length})',
                                    style: theme.textTheme.titleMedium,
                                  ),
                                ),
                                AnimatedRotation(
                                  turns: showTags ? 0.5 : 0,
                                  duration: feedMotion(context),
                                  child: const Icon(Icons.expand_more_rounded),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (showTags) ...[
                        Text(
                          'Elige temas para recomendar tu publicación. La audiencia se mantiene.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: c.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: Space.sm),
                        ref
                            .watch(interests)
                            .when(
                              loading: () => const LinearProgressIndicator(
                                semanticsLabel: 'Cargando intereses',
                              ),
                              error: (_, _) => TextButton(
                                onPressed: () => ref.invalidate(interests),
                                child: const Text('Volver a cargar etiquetas'),
                              ),
                              data: (items) => Wrap(
                                spacing: Space.sm,
                                children: [
                                  for (final item in items)
                                    _Choice(
                                      label: item.name,
                                      selected: tags.contains(item.id),
                                      onTap: () => setState(() {
                                        if (!tags.remove(item.id)) {
                                          tags.add(item.id);
                                        }
                                      }),
                                    ),
                                ],
                              ),
                            ),
                      ],
                      const Divider(),
                      if (photo case final image?) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(
                            image.bytes,
                            fit: BoxFit.contain,
                            height: 180,
                            cacheWidth: 720,
                            semanticLabel: 'Foto seleccionada',
                            errorBuilder: (_, _, _) => const Text(
                              'No se pudo mostrar la foto. Selecciona otra.',
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: sending
                              ? null
                              : () => setState(() => photo = null),
                          icon: const Icon(Icons.close_rounded),
                          label: const Text('Quitar foto'),
                        ),
                      ] else
                        TextButton.icon(
                          onPressed: sending ? null : choosePhoto,
                          icon: const Icon(Icons.add_photo_alternate_outlined),
                          label: const Text('Añadir foto'),
                        ),
                      if (listing case final item?) ...[
                        ListingCard(item),
                        TextButton.icon(
                          onPressed: () => setState(() => listing = null),
                          icon: const Icon(Icons.close_rounded),
                          label: const Text('Quitar artículo'),
                        ),
                      ] else
                        TextButton.icon(
                          onPressed: sending ? null : chooseListing,
                          icon: const Icon(Icons.storefront_outlined),
                          label: const Text('Vincular artículo'),
                        ),
                    ],
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Container(
                    decoration: BoxDecoration(
                      color: c.surface,
                      border: Border(top: BorderSide(color: c.outlineVariant)),
                    ),
                    padding: const EdgeInsets.fromLTRB(
                      Space.lg,
                      Space.sm,
                      Space.lg,
                      Space.sm,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (error != null) InlineError(error!),
                        FilledButton(
                          onPressed: sending ? null : submit,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: Space.sm,
                            ),
                            child: Text(
                              sending ? 'Publicando…' : 'Publicar',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                        if (sending)
                          const LinearProgressIndicator(
                            semanticsLabel: 'Enviando publicación',
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final ink = selected ? c.onPrimary : c.onSurface;
    final radius = BorderRadius.circular(icon == null ? 24 : 14);
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.xs),
            child: AnimatedContainer(
              duration: feedMotion(context),
              padding: const EdgeInsets.symmetric(
                horizontal: Space.md,
                vertical: Space.sm,
              ),
              decoration: BoxDecoration(
                color: selected ? c.primary : c.surface,
                borderRadius: radius,
                border: Border.all(
                  color: selected ? c.primary : c.outlineVariant,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSwitcher(
                    duration: feedMotion(context),
                    child: Icon(
                      selected
                          ? Icons.check_rounded
                          : icon ?? Icons.add_rounded,
                      key: ValueKey(selected),
                      color: selected ? ink : c.primary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: Space.sm),
                  Flexible(
                    child: Text(
                      label,
                      style: theme.textTheme.labelLarge?.copyWith(color: ink),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
