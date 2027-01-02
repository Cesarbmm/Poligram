import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../../app/theme/poligram_theme.dart';
import '../../../../core/media/gallery_image.dart';
import '../../../../shared/widgets/ui.dart';
import '../../../feed/presentation/screens/feed_surface.dart';
import '../../domain/repositories/community_repository.dart';
import '../../domain/repositories/event_management_repository.dart';
import '../providers/events.dart';
import '../widgets/event_cover_image.dart';

tz.Location get _zone => tz.getLocation('America/Guayaquil');

class EditEventScreen extends ConsumerStatefulWidget {
  const EditEventScreen(this.id, {super.key});
  final String id;

  @override
  ConsumerState<EditEventScreen> createState() => _EditEventScreenState();
}

class _EditEventScreenState extends ConsumerState<EditEventScreen> {
  final title = TextEditingController();
  final description = TextEditingController();
  final location = TextEditingController();
  final capacityController = TextEditingController();

  bool initialized = false;
  DateTime? originalStartsUtc;
  DateTime? day;
  TimeOfDay? start;
  int durationMinutes = 60;
  bool startsChanged = false;
  String? currentPhotoPath;
  GalleryImage? newPhoto;
  bool clearPhoto = false;
  String? error;

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    location.dispose();
    capacityController.dispose();
    super.dispose();
  }

  void _seed(EventDetailView item) {
    if (initialized) return;
    initialized = true;
    final e = item.event;
    title.text = e.title;
    description.text = item.description;
    location.text = e.location;
    capacityController.text = e.capacity?.toString() ?? '';
    originalStartsUtc = e.startsAt;
    final localStart = tz.TZDateTime.from(e.startsAt, _zone);
    day = DateTime(localStart.year, localStart.month, localStart.day);
    start = TimeOfDay(hour: localStart.hour, minute: localStart.minute);
    final diff = e.endsAt.difference(e.startsAt).inMinutes;
    durationMinutes = diff > 0 ? diff : 60;
    currentPhotoPath = item.photoPath;
  }

  Future<void> _pickDay() async {
    final now = tz.TZDateTime.now(_zone);
    final today = DateTime(now.year, now.month, now.day);
    final first = day != null && day!.isBefore(today) ? day! : today;
    final result = await showDatePicker(
      context: context,
      firstDate: first,
      initialDate: day ?? today,
      lastDate: DateTime(now.year + 3, now.month, now.day),
    );
    if (mounted && result != null) {
      setState(() {
        day = result;
        startsChanged = true;
        error = null;
      });
    }
  }

  Future<void> _pickTime() async {
    final result = await showTimePicker(
      context: context,
      initialTime: start ?? const TimeOfDay(hour: 10, minute: 0),
    );
    if (mounted && result != null) {
      setState(() {
        start = result;
        startsChanged = true;
        error = null;
      });
    }
  }

  Future<void> _choosePhoto() async {
    try {
      final result = await ref
          .read(eventManagementActions.notifier)
          .choosePhoto();
      if (!mounted || result == null) return;
      setState(() {
        newPhoto = result;
        clearPhoto = false;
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

  Future<void> _submit(EventDetailView item) async {
    FocusScope.of(context).unfocus();
    if (day == null || start == null) {
      setState(() => error = 'Selecciona la fecha y hora del evento.');
      return;
    }
    int? capacity;
    final rawCap = capacityController.text.trim();
    if (rawCap.isNotEmpty) {
      capacity = int.tryParse(rawCap);
      if (capacity == null || capacity < 1 || capacity > 10000) {
        setState(() => error = 'El cupo debe ser un número entre 1 y 10 000.');
        return;
      }
    }
    final localStart = tz.TZDateTime(
      _zone,
      day!.year,
      day!.month,
      day!.day,
      start!.hour,
      start!.minute,
    );
    final startsUtc = startsChanged
        ? localStart.toUtc()
        : (originalStartsUtc ?? localStart.toUtc());
    final endsUtc = startsUtc.add(Duration(minutes: durationMinutes));

    final draft = EventUpdateDraft(
      eventId: widget.id,
      title: title.text,
      description: description.text,
      location: location.text,
      startsAt: startsUtc,
      endsAt: endsUtc,
      seatsTaken: item.seatsTaken,
      capacity: capacity,
      photo: newPhoto,
      clearPhoto: clearPhoto,
      startsChanged: startsChanged,
    );
    setState(() => error = draft.error);
    if (error != null) return;

    try {
      await ref
          .read(eventManagementActions.notifier)
          .update(draft, previousPhotoPath: currentPhotoPath);
      if (!mounted) return;
      context.pop();
    } catch (e) {
      if (mounted) {
        setState(
          () => error = eventErrorMessage(
            e,
            'No se pudieron guardar los cambios del evento.',
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(eventManagementActions);
    final theme = Theme.of(context);
    return FeedSurface(
      child: ref
          .watch(eventDetailView(widget.id))
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => FeatureState(
              'No se pudo cargar el evento',
              'Revisa tu conexión.',
              onRetry: () => ref.invalidate(eventDetailView(widget.id)),
            ),
            data: (item) {
              if (item == null ||
                  !item.canManage ||
                  item.event.status != EventStatus.scheduled) {
                return const FeatureState(
                  'No editable',
                  'Solo quien organiza o modera puede editar un evento programado.',
                );
              }
              _seed(item);
              final durationOptions = <int>{
                60,
                120,
                180,
                240,
                360,
                480,
                durationMinutes,
              }.toList()..sort();

              return AbsorbPointer(
                absorbing: busy,
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.all(Space.lg),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(Space.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Editar evento',
                              style: theme.textTheme.headlineSmall,
                            ),
                            const SizedBox(height: Space.md),
                            TextField(
                              controller: title,
                              maxLength: 120,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: const InputDecoration(
                                labelText: 'Título del evento',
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
                              ),
                            ),
                            const SizedBox(height: Space.md),
                            TextField(
                              controller: capacityController,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: 'Cupo máximo (opcional)',
                                helperText:
                                    'Asistentes confirmados actualmente: ${item.seatsTaken}',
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
                            Text('Portada', style: theme.textTheme.titleMedium),
                            const SizedBox(height: Space.sm),
                            if (newPhoto case final picked?) ...[
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.memory(
                                  picked.bytes,
                                  height: 160,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                  cacheWidth: 720,
                                ),
                              ),
                              Wrap(
                                spacing: Space.sm,
                                children: [
                                  TextButton.icon(
                                    onPressed: busy ? null : _choosePhoto,
                                    icon: const Icon(Icons.edit_outlined),
                                    label: const Text('Cambiar'),
                                  ),
                                  TextButton.icon(
                                    onPressed: busy
                                        ? null
                                        : () => setState(() {
                                            newPhoto = null;
                                            clearPhoto = true;
                                          }),
                                    icon: const Icon(Icons.close_rounded),
                                    label: const Text('Quitar portada'),
                                  ),
                                ],
                              ),
                            ] else if (!clearPhoto &&
                                currentPhotoPath != null) ...[
                              SizedBox(
                                height: 160,
                                width: double.infinity,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: EventCoverImage(
                                    path: currentPhotoPath!,
                                    label: 'Portada actual',
                                    placeholder: const ColoredBox(
                                      color: Color(0xFF1F2937),
                                    ),
                                  ),
                                ),
                              ),
                              Wrap(
                                spacing: Space.sm,
                                children: [
                                  TextButton.icon(
                                    onPressed: busy ? null : _choosePhoto,
                                    icon: const Icon(
                                      Icons.add_photo_alternate_outlined,
                                    ),
                                    label: const Text('Reemplazar'),
                                  ),
                                  TextButton.icon(
                                    onPressed: busy
                                        ? null
                                        : () =>
                                              setState(() => clearPhoto = true),
                                    icon: const Icon(Icons.close_rounded),
                                    label: const Text('Quitar portada'),
                                  ),
                                ],
                              ),
                            ] else
                              OutlinedButton.icon(
                                onPressed: busy ? null : _choosePhoto,
                                icon: const Icon(
                                  Icons.add_photo_alternate_outlined,
                                ),
                                label: const Text('Elegir portada'),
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
                                onPressed: _pickDay,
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
                                onPressed: _pickTime,
                                icon: const Icon(Icons.schedule_outlined),
                                label: Text(
                                  start == null
                                      ? 'Elegir hora'
                                      : start!.format(context),
                                ),
                              ),
                            ),
                            const SizedBox(height: Space.md),
                            Text(
                              'Duración',
                              style: theme.textTheme.titleMedium,
                            ),
                            Wrap(
                              spacing: Space.sm,
                              children: [
                                for (final mins in durationOptions)
                                  ChoiceChip(
                                    label: Text(
                                      mins % 60 == 0
                                          ? '${mins ~/ 60} h'
                                          : '$mins min',
                                    ),
                                    selected: durationMinutes == mins,
                                    onSelected: (_) =>
                                        setState(() => durationMinutes = mins),
                                  ),
                              ],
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
                      onPressed: busy ? null : () => _submit(item),
                      icon: const Icon(Icons.save_outlined),
                      label: Text(busy ? 'Guardando…' : 'Guardar cambios'),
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
