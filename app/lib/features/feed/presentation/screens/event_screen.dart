import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../../app/theme/poligram_theme.dart';
import '../../../../shared/widgets/ui.dart';
import '../../../communities/domain/repositories/community_repository.dart';
import '../providers/feed.dart';
import 'activity.dart';
import 'feed_surface.dart';

tz.Location get _zone => tz.getLocation('America/Guayaquil');

String eventDate(BuildContext context, DateTime value) {
  final date = tz.TZDateTime.from(value, _zone);
  return '${MaterialLocalizations.of(context).formatMediumDate(date)} · ${TimeOfDay.fromDateTime(date).format(context)}';
}

// Title and location are canonical event fields available on both the feed
// and detail. A neutral banner is used when no theme can be inferred.
EventVisualKind eventVisualKind(String title, String location) {
  var text = '$title $location'.toLowerCase();
  for (final (from, to) in [
    ('á', 'a'),
    ('é', 'e'),
    ('í', 'i'),
    ('ó', 'o'),
    ('ú', 'u'),
    ('ü', 'u'),
  ]) {
    text = text.replaceAll(from, to);
  }
  final words = text.split(RegExp(r'[^a-z0-9]+')).toSet();
  bool has(Iterable<String> values) => values.any(words.contains);
  if (has([
    'futbol',
    'futsal',
    'basquet',
    'basket',
    'baloncesto',
    'voleibol',
    'voley',
    'deporte',
    'deportes',
    'deportivo',
    'deportiva',
    'campeonato',
    'torneo',
    'torneos',
    'partido',
    'partidos',
    'basquetbol',
    'basketball',
    'atletismo',
    'maraton',
    'natacion',
    'cancha',
    'gimnasio',
  ])) {
    return EventVisualKind.sports;
  }
  if (has([
    'fiesta',
    'fiestas',
    'festival',
    'baile',
    'danza',
    'musica',
    'concierto',
    'conciertos',
    'cultura',
    'cultural',
    'cine',
    'karaoke',
    'celebracion',
    'feria',
    'arte',
    'artes',
  ])) {
    return EventVisualKind.celebration;
  }
  if (has([
    'robotica',
    'robot',
    'robots',
    'tecnologia',
    'tecnologico',
    'programacion',
    'hackathon',
    'software',
    'hardware',
    'ia',
    'inteligencia',
    'artificial',
    'sistemas',
    'computacion',
    'informatica',
    'ciberseguridad',
    'electronica',
    'innovacion',
    'digital',
  ])) {
    return EventVisualKind.technology;
  }
  if (has([
    'estudio',
    'estudios',
    'estudiar',
    'academico',
    'academica',
    'lectura',
    'libros',
    'biblioteca',
    'curso',
    'cursos',
    'clase',
    'examen',
    'calculo',
    'matematicas',
    'ciencia',
    'ciencias',
    'charla',
    'conferencia',
    'seminario',
    'taller',
    'investigacion',
    'laboratorio',
  ])) {
    return EventVisualKind.study;
  }
  return EventVisualKind.general;
}

class EventBanner extends StatelessWidget {
  const EventBanner(this.event, {this.onTap, super.key});
  final CommunityEvent event;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tone = eventBannerTone(eventVisualKind(event.title, event.location));
    const ink = eventBannerInk;
    return Material(
      color: tone.start,
      borderRadius: BorderRadius.circular(FeedStyle.radius),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.bottomRight,
            colors: [tone.start, tone.end],
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        Positioned(
                          right: -40,
                          top: -32,
                          child: Container(
                            width: 210,
                            height: 210,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: tone.accent.withValues(alpha: .20),
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: -12,
                          top: -5,
                          child: Container(
                            width: 156,
                            height: 156,
                            decoration: BoxDecoration(
                              color: tone.accent.withValues(alpha: .055),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: tone.accent.withValues(alpha: .17),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 7,
                          top: 17,
                          child: Transform.rotate(
                            angle: -.13,
                            child: Icon(
                              tone.icon,
                              size: 118,
                              color: tone.accent.withValues(alpha: .15),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 10,
                          top: 30,
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: tone.accent.withValues(alpha: .82),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(Space.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(tone.icon, color: tone.accent, size: 22),
                        const SizedBox(width: Space.sm),
                        Expanded(
                          child: Text(
                            tone.label,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: tone.accent,
                            ),
                          ),
                        ),
                        if (onTap != null)
                          const Icon(Icons.chevron_right_rounded, color: ink),
                      ],
                    ),
                    const SizedBox(height: Space.md),
                    Text(
                      event.title,
                      style: theme.textTheme.titleLarge?.copyWith(color: ink),
                    ),
                    const SizedBox(height: Space.md),
                    _EventLine(
                      Icons.schedule_rounded,
                      eventDate(context, event.startsAt),
                      color: ink,
                    ),
                    const SizedBox(height: Space.sm),
                    _EventLine(
                      Icons.location_on_outlined,
                      event.location,
                      color: ink,
                    ),
                    if (onTap != null) ...[
                      const SizedBox(height: Space.md),
                      Text(
                        'Ver evento',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: ink,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EventLine extends StatelessWidget {
  const _EventLine(this.icon, this.text, {this.color});
  final IconData icon;
  final String text;
  final Color? color;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(
        icon,
        size: 20,
        color: color ?? Theme.of(context).colorScheme.primary,
      ),
      const SizedBox(width: Space.sm),
      Expanded(
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: color),
        ),
      ),
    ],
  );
}

class CreateEventScreen extends ConsumerStatefulWidget {
  const CreateEventScreen({super.key});
  @override
  ConsumerState<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _CreateEventScreenState extends ConsumerState<CreateEventScreen> {
  final title = TextEditingController(),
      description = TextEditingController(),
      location = TextEditingController();
  String? community, error;
  DateTime? day;
  TimeOfDay? start;
  int hours = 1;

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    location.dispose();
    super.dispose();
  }

  Future<void> pickDay() async {
    final now = tz.TZDateTime.now(_zone);
    final date = DateTime(now.year, now.month, now.day);
    final result = await showDatePicker(
      context: context,
      firstDate: date,
      initialDate: day ?? date,
      lastDate: DateTime(now.year + 3, now.month, now.day),
    );
    if (mounted && result != null) {
      setState(() {
        day = result;
        error = null;
      });
    }
  }

  Future<void> pickTime() async {
    final result = await showTimePicker(
      context: context,
      initialTime: start ?? const TimeOfDay(hour: 10, minute: 0),
    );
    if (mounted && result != null) {
      setState(() {
        start = result;
        error = null;
      });
    }
  }

  Future<void> submit() async {
    FocusScope.of(context).unfocus();
    if (day == null || start == null) {
      setState(() => error = 'Selecciona la fecha y hora del evento.');
      return;
    }
    final at = tz.TZDateTime(
      _zone,
      day!.year,
      day!.month,
      day!.day,
      start!.hour,
      start!.minute,
    );
    final draft = EventDraft(
      communityId: community,
      title: title.text,
      description: description.text,
      location: location.text,
      startsAt: at.toUtc(),
      endsAt: at.add(Duration(hours: hours)).toUtc(),
    );
    setState(() => error = draft.error);
    if (error != null) return;
    try {
      final id = await ref.read(eventActions.notifier).publish(draft);
      if (!mounted || id == null) return;
      context.go('/inicio');
      context.push('/eventos/$id');
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'No se pudo publicar el evento. Verifica la comunidad y la conexión.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(eventActions);
    return FeedSurface(
      child: Builder(
        builder: (context) {
          final theme = Theme.of(context);
          return AbsorbPointer(
            absorbing: busy,
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(Space.lg),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(Space.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Organiza un encuentro',
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: Space.md),
                        TextField(
                          controller: title,
                          maxLength: 120,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Título del evento',
                            prefixIcon: Icon(Icons.event_outlined),
                          ),
                        ),
                        const SizedBox(height: Space.md),
                        TextField(
                          controller: description,
                          maxLength: 5000,
                          minLines: 3,
                          maxLines: 6,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Descripción',
                            alignLabelWithHint: true,
                          ),
                        ),
                        const SizedBox(height: Space.md),
                        TextField(
                          controller: location,
                          maxLength: 200,
                          decoration: const InputDecoration(
                            labelText: 'Lugar',
                            prefixIcon: Icon(Icons.location_on_outlined),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: Space.md),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(Space.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Fecha y hora · Ecuador',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: Space.sm),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: pickDay,
                            icon: const Icon(Icons.calendar_today_outlined),
                            label: Text(
                              day == null
                                  ? 'Elegir fecha'
                                  : MaterialLocalizations.of(context)
                                        .formatMediumDate(day!),
                            ),
                          ),
                        ),
                        const SizedBox(height: Space.sm),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: pickTime,
                            icon: const Icon(Icons.schedule_outlined),
                            label: Text(
                              start == null
                                  ? 'Elegir hora'
                                  : start!.format(context),
                            ),
                          ),
                        ),
                        const SizedBox(height: Space.md),
                        Text('Duración', style: theme.textTheme.titleMedium),
                        Wrap(
                          spacing: Space.sm,
                          children: [
                            for (final h in [1, 2, 3, 4, 6, 8])
                              ChoiceChip(
                                label: Text('$h h'),
                                selected: hours == h,
                                onSelected: (_) => setState(() => hours = h),
                                materialTapTargetSize:
                                    MaterialTapTargetSize.padded,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: Space.md),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(Space.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Comunidad organizadora',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: Space.sm),
                        ref
                            .watch(memberships)
                            .when(
                              loading: () => const LinearProgressIndicator(),
                              error: (_, _) => TextButton(
                                onPressed: () => ref.invalidate(memberships),
                                child: const Text('Reintentar comunidades'),
                              ),
                              data: (items) => items.isEmpty
                                  ? const Text(
                                      'Debes pertenecer a una comunidad para publicar un evento.',
                                    )
                                  : Wrap(
                                      spacing: Space.sm,
                                      runSpacing: Space.xs,
                                      children: [
                                        for (final item in items)
                                          ChoiceChip(
                                            label: Text(item.name),
                                            selected: community == item.id,
                                            onSelected: (_) => setState(() {
                                              community = item.id;
                                              error = null;
                                            }),
                                            materialTapTargetSize:
                                                MaterialTapTargetSize.padded,
                                          ),
                                      ],
                                    ),
                            ),
                        const SizedBox(height: Space.sm),
                        Text(
                          'Se respetará la visibilidad de la comunidad.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: Space.md),
                  InlineError(error!),
                ],
                const SizedBox(height: Space.lg),
                FilledButton.icon(
                  onPressed: busy ? null : submit,
                  icon: const Icon(Icons.event_available_outlined),
                  label: Text(busy ? 'Publicando…' : 'Publicar evento'),
                ),
                if (busy) const LinearProgressIndicator(),
              ],
            ),
          );
        },
      ),
    );
  }
}

class EventDetailScreen extends ConsumerWidget {
  const EventDetailScreen(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FeedSurface(
    child: Builder(
      builder: (context) {
        final theme = Theme.of(context);
        final busy = ref.watch(eventActions);
        return ref
            .watch(eventDetails(id))
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => FeatureState(
                'No se pudo cargar el evento',
                'Revisa tu conexión.',
                onRetry: () => ref.invalidate(eventDetails(id)),
              ),
              data: (item) {
                if (item == null) {
                  return const FeatureState(
                    'Evento no disponible',
                    'No tienes acceso al evento.',
                  );
                }
                final e = item.event;
                final open =
                    e.status == EventStatus.scheduled &&
                    e.startsAt.isAfter(DateTime.now());
                return RefreshIndicator(
                  onRefresh: () => ref.refresh(eventDetails(id).future),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(Space.lg),
                    children: [
                      EventBanner(e),
                      const SizedBox(height: Space.md),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(Space.lg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  StudentAvatar(item.organizer),
                                  const SizedBox(width: Space.md),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.organizer,
                                          style: theme.textTheme.titleMedium,
                                        ),
                                        Text(
                                          item.community,
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: Space.lg),
                              Text(
                                item.description,
                                style: theme.textTheme.bodyLarge,
                              ),
                              const SizedBox(height: Space.md),
                              _EventLine(
                                Icons.event_available_outlined,
                                'Finaliza ${eventDate(context, e.endsAt)}',
                              ),
                              const SizedBox(height: Space.md),
                              _EventLine(
                                Icons.people_outline_rounded,
                                '${item.participants} asistentes visibles${e.capacity == null ? '' : ' · cupo máximo ${e.capacity}'}',
                              ),
                              const SizedBox(height: Space.md),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  onPressed: !open || item.joined || busy
                                      ? null
                                      : () async {
                                          try {
                                            await ref
                                                .read(eventActions.notifier)
                                                .reserve(id);
                                          } catch (_) {
                                            if (context.mounted) {
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                    const SnackBar(
                                                      content: Text(
                                                        'No se pudo confirmar. Revisa los cupos y el estado del evento.',
                                                      ),
                                                    ),
                                                  );
                                            }
                                          }
                                        },
                                  icon: Icon(
                                    item.joined
                                        ? Icons.check_circle_outline
                                        : Icons.event_available_outlined,
                                  ),
                                  label: Text(
                                    item.joined
                                        ? 'Asistencia confirmada'
                                        : !open
                                        ? 'Evento cerrado'
                                        : busy
                                        ? 'Confirmando…'
                                        : 'Confirmar asistencia',
                                  ),
                                ),
                              ),
                              if (item.postId case final postId?) ...[
                                const SizedBox(height: Space.md),
                                ActivityBar(postId, detail: false),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
      },
    ),
  );
}
