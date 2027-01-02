import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poligram/core/media/gallery_image.dart';
import 'package:poligram/features/communities/domain/repositories/community_repository.dart';
import 'package:poligram/features/communities/domain/repositories/event_management_repository.dart';
import 'package:poligram/features/communities/presentation/providers/events.dart';
import 'package:poligram/features/communities/presentation/screens/edit_event_screen.dart';
import 'package:poligram/features/communities/presentation/screens/my_events_screen.dart';
import 'package:poligram/features/feed/presentation/providers/feed.dart';
import 'package:poligram/features/feed/presentation/screens/event_screen.dart';
import 'package:timezone/data/latest.dart' as tz;

class _FakeEventManagement implements EventManagementRepository {
  _FakeEventManagement({
    required this.detail,
    this.plans = const {},
    this.participants = const [],
  });

  EventDetailView? detail;
  final Map<MyEventsScope, List<MyEventItem>> plans;
  final List<EventParticipant> participants;
  final List<String> calls = [];

  @override
  Future<GalleryImage?> choosePhoto() async => null;

  @override
  Future<Uri> privatePhoto(String path) async =>
      Uri.parse('https://example.invalid/$path');

  @override
  Future<String> publish(ManagedEventDraft draft) async {
    calls.add('publish');
    return 'ev-new';
  }

  @override
  Future<EventDetailView?> findEvent(String id) async => detail;

  @override
  Future<void> updateEvent(
    EventUpdateDraft draft, {
    String? previousPhotoPath,
  }) async {
    calls.add('update:${draft.eventId}');
  }

  @override
  Future<void> setEventStatus(String id, EventStatus status) async {
    calls.add('status:${status.name}');
    if (detail != null) {
      final e = detail!.event;
      detail = EventDetailView(
        event: (
          id: e.id,
          communityId: e.communityId,
          title: e.title,
          location: e.location,
          startsAt: e.startsAt,
          endsAt: e.endsAt,
          status: status,
          capacity: e.capacity,
        ),
        description: detail!.description,
        organizerId: detail!.organizerId,
        organizer: detail!.organizer,
        community: detail!.community,
        participants: detail!.participants,
        seatsTaken: detail!.seatsTaken,
        joined: detail!.joined,
        canManage: detail!.canManage,
        photoPath: detail!.photoPath,
        postId: detail!.postId,
      );
    }
  }

  @override
  Future<void> reserveEvent(String id) async {
    calls.add('reserve:$id');
    if (detail != null) {
      detail = EventDetailView(
        event: detail!.event,
        description: detail!.description,
        organizerId: detail!.organizerId,
        organizer: detail!.organizer,
        community: detail!.community,
        participants: detail!.participants + 1,
        seatsTaken: detail!.seatsTaken + 1,
        joined: true,
        canManage: detail!.canManage,
        photoPath: detail!.photoPath,
        postId: detail!.postId,
      );
    }
  }

  @override
  Future<void> cancelReservation(String id) async {
    calls.add('cancel:$id');
    if (detail != null) {
      detail = EventDetailView(
        event: detail!.event,
        description: detail!.description,
        organizerId: detail!.organizerId,
        organizer: detail!.organizer,
        community: detail!.community,
        participants: detail!.participants - 1,
        seatsTaken: detail!.seatsTaken - 1,
        joined: false,
        canManage: detail!.canManage,
        photoPath: detail!.photoPath,
        postId: detail!.postId,
      );
    }
  }

  @override
  Future<List<MyEventItem>> listMyEvents({
    MyEventsScope scope = MyEventsScope.upcoming,
    int offset = 0,
    int limit = 20,
  }) async => plans[scope] ?? const [];

  @override
  Future<List<EventParticipant>> listParticipants(
    String eventId, {
    int offset = 0,
    int limit = 20,
  }) async => participants;
}

Widget _wrap(
  Widget child,
  _FakeEventManagement repo, {
  double textScale = 1.0,
  Brightness brightness = Brightness.light,
}) => ProviderScope(
  overrides: [
    eventManagementRepository.overrideWithValue(repo),
    memberships.overrideWith((ref) async => []),
  ],
  child: MaterialApp(
    theme: ThemeData(brightness: brightness, useMaterial3: true),
    builder: (_, body) => MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: body!,
    ),
    home: Scaffold(body: child),
  ),
);

EventDetailView _sampleEvent({
  DateTime? startsAt,
  int? capacity = 10,
  int participants = 3,
  int seatsTaken = 3,
  bool joined = false,
  bool canManage = false,
  EventStatus status = EventStatus.scheduled,
}) {
  final start = startsAt ?? DateTime.now().toUtc().add(const Duration(days: 2));
  return EventDetailView(
    event: (
      id: 'ev-1',
      communityId: 'com-1',
      title: 'Torneo de Fútbol Politécnico',
      location: 'Canchas EPN',
      startsAt: start,
      endsAt: start.add(const Duration(hours: 2)),
      status: status,
      capacity: capacity,
    ),
    description: 'Encuentro deportivo entre carreras.',
    organizerId: 'org-1',
    organizer: 'Ana Pérez',
    community: 'Fútbol EPN',
    participants: participants,
    seatsTaken: seatsTaken,
    joined: joined,
    canManage: canManage,
  );
}

void main() {

  setUpAll(() {
    tz.initializeTimeZones();
  });
  testWidgets('EventDetailScreen confirma y cancela asistencia', (
    tester,
  ) async {
    final repo = _FakeEventManagement(
      detail: _sampleEvent(),
      participants: [
        (
          userId: 'u-1',
          displayName: 'Carlos Ruiz',
          nickname: 'cruiz',
          avatarPath: null,
          joinedAt: DateTime.now().toUtc(),
        ),
      ],
    );

    await tester.pumpWidget(_wrap(const EventDetailScreen('ev-1'), repo));
    await tester.pumpAndSettle();

    expect(find.textContaining('3/10 cupos ocupados'), findsOneWidget);
    expect(find.text('Confirmar asistencia'), findsOneWidget);
    expect(find.text('Editar evento'), findsNothing);

    await tester.tap(find.text('Confirmar asistencia'));
    await tester.pumpAndSettle();
    expect(repo.calls, contains('reserve:ev-1'));
    expect(find.text('Asistencia confirmada'), findsOneWidget);
    expect(find.text('Cancelar asistencia'), findsOneWidget);

    await tester.tap(find.text('Cancelar asistencia'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Cancelar asistencia'));
    await tester.pumpAndSettle();
    expect(repo.calls, contains('cancel:ev-1'));
    expect(find.text('Confirmar asistencia'), findsOneWidget);
  });

  testWidgets('EventDetailScreen bloquea reserva si está lleno', (
    tester,
  ) async {
    final repo = _FakeEventManagement(
      detail: _sampleEvent(capacity: 5, participants: 4, seatsTaken: 5),
    );
    await tester.pumpWidget(_wrap(const EventDetailScreen('ev-1'), repo));
    await tester.pumpAndSettle();

    expect(find.textContaining('Cupos llenos'), findsWidgets);
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Cupos llenos'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('EventDetailScreen muestra completar solo si ya inició', (
    tester,
  ) async {
    final repo = _FakeEventManagement(
      detail: _sampleEvent(
        startsAt: DateTime.now().toUtc().subtract(const Duration(minutes: 30)),
        canManage: true,
      ),
    );
    await tester.pumpWidget(_wrap(const EventDetailScreen('ev-1'), repo));
    await tester.pumpAndSettle();

    expect(find.text('Editar evento'), findsOneWidget);
    expect(find.text('Marcar como completado'), findsOneWidget);
    expect(find.text('Cancelar evento'), findsOneWidget);
  });

  testWidgets('EditEventScreen impide bajar cupo bajo asistentes actuales', (
    tester,
  ) async {
    final repo = _FakeEventManagement(
      detail: _sampleEvent(capacity: 10, seatsTaken: 5, canManage: true),
    );
    await tester.pumpWidget(_wrap(const EditEventScreen('ev-1'), repo));
    await tester.pumpAndSettle();

    final capField = find.widgetWithText(TextField, 'Cupo máximo (opcional)');
    await tester.enterText(capField, '3');

    final saveBtn = find.widgetWithText(FilledButton, 'Guardar cambios');
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(saveBtn, 200, scrollable: scrollable);
    await tester.ensureVisible(saveBtn);
    await tester.pumpAndSettle();
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(
      find.text('El cupo no puede ser menor a los asistentes confirmados (5).'),
      findsOneWidget,
    );
    expect(repo.calls, isEmpty);
  });

  testWidgets('MyEventsScreen cambia pestañas en 320x568 escala 2.0', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final start = DateTime.now().toUtc().add(const Duration(days: 1));
    final repo = _FakeEventManagement(
      detail: _sampleEvent(),
      plans: {
        MyEventsScope.upcoming: [
          (
            event: (
              id: 'ev-up',
              communityId: 'com-1',
              title: 'Taller de Cálculo',
              location: 'Biblioteca',
              startsAt: start,
              endsAt: start.add(const Duration(hours: 2)),
              status: EventStatus.scheduled,
              capacity: 20,
            ),
            communityName: 'Ciencias EPN',
            participants: 4,
            seatsTaken: 4,
            photoPath: null,
            joined: true,
            isOrganizer: false,
            canManage: false,
          ),
        ],
        MyEventsScope.past: [
          (
            event: (
              id: 'ev-past',
              communityId: 'com-1',
              title: 'Concierto Campus',
              location: 'Plaza',
              startsAt: start.subtract(const Duration(days: 7)),
              endsAt: start.subtract(const Duration(days: 7, hours: -2)),
              status: EventStatus.cancelled,
              capacity: null,
            ),
            communityName: 'Cultura EPN',
            participants: 1,
            seatsTaken: 1,
            photoPath: null,
            joined: true,
            isOrganizer: false,
            canManage: false,
          ),
        ],
      },
    );

    await tester.pumpWidget(
      _wrap(
        const MyEventsScreen(),
        repo,
        brightness: Brightness.dark,
        textScale: 2.0,
      ),
    );
    await tester.pumpAndSettle();

    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Taller de Cálculo'),
      200,
      scrollable: scrollable,
    );
    expect(find.text('Taller de Cálculo'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final pastChip = find.widgetWithText(FilterChip, 'Pasados');
    await tester.scrollUntilVisible(pastChip, -200, scrollable: scrollable);
    await tester.ensureVisible(pastChip);
    await tester.pumpAndSettle();
    await tester.tap(pastChip);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Concierto Campus'),
      200,
      scrollable: scrollable,
    );
    expect(find.text('Concierto Campus'), findsOneWidget);
    expect(find.text('Cancelado'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
