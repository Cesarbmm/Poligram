import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poligram/app/theme/poligram_theme.dart';
import 'package:poligram/features/auth/presentation/providers/account.dart';
import 'package:poligram/features/communities/domain/repositories/community_repository.dart';
import 'package:poligram/features/feed/data/repositories/supabase_feed.dart';
import 'package:poligram/features/feed/domain/repositories/feed_repository.dart';
import 'package:poligram/features/feed/presentation/providers/feed.dart';
import 'package:poligram/features/feed/presentation/screens/feed_screen.dart';
import 'package:poligram/features/feed/presentation/screens/activity.dart';
import 'package:poligram/features/feed/presentation/screens/poll_panel.dart';
import 'package:poligram/features/feed/presentation/screens/create_screen.dart';
import 'package:poligram/features/feed/presentation/screens/event_screen.dart';
import 'package:poligram/features/feed/presentation/screens/reaction_picker.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:poligram/core/media/gallery_image.dart';
import 'package:poligram/features/communities/domain/repositories/event_management_repository.dart';
import 'package:poligram/features/communities/presentation/providers/events.dart';

import 'navigation_test.dart' show TestAccounts;

class Reader implements FeedRepository {
  Activity current = const Activity();
  @override
  Future<Activity> activity(String id) async => current;
  @override
  Future<void> interact(String id, PostAction action, String value) async {
    current = Activity(
      saved: action == PostAction.save ? value == 'true' : current.saved,
      mine: action == PostAction.reaction && value.isNotEmpty
          ? Reaction.values.byName(value)
          : null,
    );
  }

  static const sampleListing = (
    id: 'book',
    communityId: 'market',
    title: 'Libro de cálculo',
    priceCents: 425,
    status: ListingStatus.available,
  );
  @override
  Future<List<ListingSummary>> shareableListings() async => [sampleListing];

  PostPhoto? picked;
  @override
  Future<PostPhoto?> choosePhoto() async => picked;

  @override
  Future<List<CommunityChoice>> memberships() async => [
    (id: 'club', name: 'Club de lectura'),
  ];
  Draft? sent;
  @override
  Future<String> publish(Draft draft) async {
    sent = draft;
    throw StateError('sin conexión');
  }

  final calls = <int>[];
  @override
  Future<List<FeedPost>> rankedFeed({
    int limit = 20,
    int offset = 0,
    String? snapshot,
    FeedSection section = FeedSection.recommended,
  }) async {
    if (section != FeedSection.recommended) return [];
    calls.add(offset);
    if (offset > 0) expect(snapshot, 'cut');
    return List.generate(
      offset == 0 ? 20 : 1,
      (i) => FeedPost(
        id: '${i + offset}',
        authorId: 'a',
        author: 'Ana',
        body: 'Entrada ${i + offset}',
        publishedAt: DateTime.utc(2026),
        snapshot: 'cut',
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class EventsForTest implements CommunityEventsRepository {
  EventDraft? sent;
  bool joined = false;
  bool visible = true;
  @override
  Future<String> publish(EventDraft draft) async {
    sent = draft;
    throw StateError('Sin conexión');
  }

  @override
  Future<void> reserveEvent(String id) async {
    joined = true;
  }

  @override
  Future<EventDetails?> findEvent(String id) async => !visible
      ? null
      : EventDetails(
          event: (
            id: id,
            communityId: 'club',
            title: 'Taller de lectura',
            location: 'Biblioteca',
            startsAt: DateTime.now().toUtc().add(const Duration(days: 2)),
            endsAt: DateTime.now().toUtc().add(
              const Duration(days: 2, hours: 1),
            ),
            status: EventStatus.scheduled,
            capacity: null,
          ),
          description: 'Encuentro literario',
          community: 'Club de lectura',
          organizer: 'Estudiante',
          participants: joined ? 1 : 0,
          joined: joined,
        );
}

class EventManagementForTest implements EventManagementRepository {
  EventManagementForTest(this.events);

  final EventsForTest events;

  @override
  Future<GalleryImage?> choosePhoto() async => null;

  @override
  Future<Uri> privatePhoto(String path) =>
      throw UnimplementedError('privatePhoto no usado en este test');

  @override
  Future<String> publish(ManagedEventDraft draft) => events.publish(
    EventDraft(
      communityId: draft.communityId,
      title: draft.title,
      description: draft.description,
      location: draft.location,
      startsAt: draft.startsAt,
      endsAt: draft.endsAt,
    ),
  );

  @override
  Future<EventDetailView?> findEvent(String id) async {
    final details = await events.findEvent(id);
    if (details == null) return null;
    return EventDetailView(
      event: details.event,
      description: details.description,
      organizerId: 'self',
      organizer: details.organizer,
      community: details.community,
      participants: details.participants,
      seatsTaken: details.participants,
      joined: details.joined,
      canManage: false,
    );
  }

  @override
  Future<void> updateEvent(
    EventUpdateDraft draft, {
    String? previousPhotoPath,
  }) => throw UnimplementedError('updateEvent no usado en este test');

  @override
  Future<void> setEventStatus(String id, EventStatus status) =>
      throw UnimplementedError('setEventStatus no usado en este test');

  @override
  Future<void> reserveEvent(String id) => events.reserveEvent(id);

  @override
  Future<void> cancelReservation(String id) async {
    events.joined = false;
  }

  @override
  Future<List<MyEventItem>> listMyEvents({
    MyEventsScope scope = MyEventsScope.upcoming,
    int offset = 0,
    int limit = 20,
  }) async => const [];

  @override
  Future<List<EventParticipant>> listParticipants(
    String eventId, {
    int offset = 0,
    int limit = 20,
  }) async => const [];
}

void main() {
  testWidgets(
    'encuesta requiere pregunta propia y permite modificar opciones',
    (tester) async {
      final repo = Reader();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [feedRepository.overrideWithValue(repo)],
          child: const MaterialApp(home: Scaffold(body: CreateScreen())),
        ),
      );
      await tester.tap(find.text('Añadir encuesta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publicar'));
      await tester.pumpAndSettle();
      expect(repo.sent, isNull);
      Future<void> type(String label, String value) async {
        final field = find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.labelText == label,
        );
        await tester.scrollUntilVisible(
          field,
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.enterText(field, value);
        await tester.pumpAndSettle();
      }

      await type('Pregunta', '¿Qué prefieres?');
      await type('Opción 1', 'Lectura');
      await type('Opción 2', 'Música');
      final add = find.text('Añadir opción');
      await tester.scrollUntilVisible(
        add,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(add);
      await tester.pumpAndSettle();
      await type('Opción 3', 'Deporte');
      await tester.tap(find.byTooltip('Quitar opción 3'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publicar'));
      await tester.pumpAndSettle();
      expect(repo.sent?.poll?.question, '¿Qué prefieres?');
      expect(repo.sent?.poll?.options, ['Lectura', 'Música']);
    },
  );

  testWidgets('crear evento valida y conserva los campos ante un fallo', (
    tester,
  ) async {
    tz.initializeTimeZones();
    final repo = Reader();
    final events = EventsForTest();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          feedRepository.overrideWithValue(repo),
          communityEventsRepository.overrideWithValue(events),
          eventManagementRepository.overrideWithValue(
            EventManagementForTest(events),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: CreateEventScreen())),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tapVisible(Finder finder) async {
      await tester.scrollUntilVisible(
        finder,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> type(String label, String value) async {
      final field = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == label,
      );
      await tester.scrollUntilVisible(
        field,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(field, value);
      await tester.pumpAndSettle();
    }

    await type('Título del evento', 'Taller');
    await type('Descripción', 'Lectura en equipo');
    await type('Lugar', 'Biblioteca');
    await tapVisible(find.text('Elegir fecha'));
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15').last);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tapVisible(find.text('Elegir hora'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tapVisible(find.text('Club de lectura'));
    await tapVisible(find.text('Publicar evento'));
    expect(events.sent?.title, 'Taller');
    expect(events.sent?.location, 'Biblioteca');
    expect(events.sent?.communityId, 'club');
    expect(events.sent?.error, isNull);
    expect(
      find.textContaining('No se pudo publicar el evento'),
      findsOneWidget,
    );
  });

  testWidgets('detalle de evento recupera datos y confirma asistencia', (
    tester,
  ) async {
    tz.initializeTimeZones();
    final events = EventsForTest();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          communityEventsRepository.overrideWithValue(events),
          eventManagementRepository.overrideWithValue(
            EventManagementForTest(events),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: EventDetailScreen('evento')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Taller de lectura'), findsOneWidget);
    final confirm = find.text('Confirmar asistencia');
    await tester.scrollUntilVisible(confirm, 150);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(events.joined, isTrue);
    expect(find.text('Asistencia confirmada'), findsOneWidget);

    // M3 invalidates this revision when a relationship or block changes.
    events.visible = false;
    ProviderScope.containerOf(
      tester.element(find.byType(EventDetailScreen)),
      listen: false,
    ).invalidate(recommendationRevision);
    await tester.pumpAndSettle();
    expect(find.text('Evento no disponible'), findsOneWidget);
    expect(find.text('Taller de lectura'), findsNothing);
  });

  testWidgets('editor valida y conserva texto y audiencia tras fallo', (
    tester,
  ) async {
    final repo = Reader();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [feedRepository.overrideWithValue(repo)],
        child: const MaterialApp(home: Scaffold(body: CreateScreen())),
      ),
    );
    await tester.tap(find.text('Publicar'));
    await tester.pumpAndSettle();
    expect(repo.sent, isNull);
    await tester.enterText(find.byType(TextField), 'Prueba');
    await tester.tap(find.text('Solo yo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publicar'));
    await tester.pumpAndSettle();
    expect(repo.sent?.audience, Audience.self);
    expect(find.text('Prueba'), findsOneWidget);
    expect(find.textContaining('No se pudo publicar'), findsOneWidget);
  });
  testWidgets('guardar, reaccionar y retirar', (tester) async {
    final repo = Reader();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          feedRepository.overrideWithValue(repo),
          accountRepository.overrideWithValue(TestAccounts(null)),
        ],
        child: const MaterialApp(
          home: Scaffold(body: ActivityBar('post', detail: false)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Guardar'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Quitar de guardados'), findsOneWidget);
    await tester.tap(find.byTooltip('Reaccionar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Me encanta'));
    await tester.pumpAndSettle();
    expect(repo.current.mine, Reaction.love);
    await tester.tap(find.byTooltip('Reaccionar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Me divierte'));
    await tester.pumpAndSettle();
    expect(repo.current.mine, Reaction.funny);
    await tester.tap(find.byTooltip('Reaccionar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Me divierte'));
    await tester.pumpAndSettle();
    expect(repo.current.mine, isNull);
  });
  testWidgets(
    'seis reacciones flotantes de 48 dp, fila horizontal y retiro histórico',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      String? picked;
      await tester.pumpWidget(
        MaterialApp(
          theme: poligramTheme(Brightness.dark),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomLeft,
              child: ReactionControl(
                data: const Activity(mine: Reaction.support, reactions: 1),
                busy: false,
                onSelect: (value) => picked = value,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Reaccionar'));
      await tester.pumpAndSettle();
      final tray = find.byKey(const ValueKey('reaction-tray'));
      expect(tray, findsOneWidget);
      final labels = [
        'Me gusta',
        'Me encanta',
        'Me divierte',
        'Me sorprende',
        'Me entristece',
        'Me enfada',
      ];
      final centers = [
        for (final label in labels) tester.getCenter(find.byTooltip(label)),
      ];
      expect(centers.map((c) => c.dy).toSet().length, 1);
      for (var index = 1; index < centers.length; index++) {
        expect(
          centers[index].dx - centers[index - 1].dx,
          greaterThanOrEqualTo(48),
        );
      }
      expect(find.byTooltip('Apoyo'), findsNothing);
      expect(find.byTooltip('Celebro'), findsNothing);
      expect(
        tester.getRect(tray).bottom,
        lessThan(
          tester.getRect(find.byTooltip('Reaccionar', skipOffstage: false)).top,
        ),
      );
      await tester.tap(find.text('Quitar reacción anterior'));
      await tester.pumpAndSettle();
      expect(picked, '');
      expect(tester.takeException(), isNull);
    },
  );

  test('los temas de eventos se reconocen y conservan contraste', () {
    expect(
      eventVisualKind('Campeonato de fútbol', 'Campus'),
      EventVisualKind.sports,
    );
    expect(
      eventVisualKind('Grupo de estudio', 'Biblioteca'),
      EventVisualKind.study,
    );
    expect(
      eventVisualKind('Fiesta universitaria', 'Auditorio'),
      EventVisualKind.celebration,
    );
    expect(
      eventVisualKind('Taller de robótica', 'Laboratorio'),
      EventVisualKind.technology,
    );
    expect(eventVisualKind('Encuentro EPN', 'Campus'), EventVisualKind.general);
    for (final kind in EventVisualKind.values) {
      final tone = eventBannerTone(kind);
      for (final background in [tone.start, tone.end]) {
        for (final foreground in [eventBannerInk, tone.accent]) {
          expect(
            (foreground.computeLuminance() + .05) /
                (background.computeLuminance() + .05),
            greaterThanOrEqualTo(4.5),
          );
        }
      }
    }
  });

  test('filtra tamaño y firma antes de enviar a Storage', () {
    expect(() => PostPhoto(Uint8List(5242881)), throwsFormatException);
    expect(() => PostPhoto(Uint8List(40)), throwsFormatException);
    final png = PostPhoto(
      Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13]),
    );
    expect(png.mime, 'image/png');
    expect(Draft('', Audience.self, {}, photo: png).error, isNull);
  });
  testWidgets(
    'selecciona foto y conserva el adjunto al fallar la publicación',
    (tester) async {
      final bytes = await rootBundle.load('assets/brand/monogram.png');
      final repo = Reader()..picked = PostPhoto(bytes.buffer.asUint8List());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [feedRepository.overrideWithValue(repo)],
          child: const MaterialApp(home: Scaffold(body: CreateScreen())),
        ),
      );
      final add = find.text('Añadir foto');
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Quitar foto'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Quitar foto'), findsOneWidget);
      final publish = find.text('Publicar');
      await tester.scrollUntilVisible(
        publish,
        150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(publish);
      await tester.pumpAndSettle();
      expect(repo.sent?.photo?.extension, 'png');
      await tester.scrollUntilVisible(
        find.text('Quitar foto'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Quitar foto'), findsOneWidget);
    },
  );
  test('encuesta valida opciones, duración, pregunta y resultados', () {
    expect(PollDraft(['A', 'a'], 24).error, isNotNull);
    expect(PollDraft(['A', 'B'], 12).error, isNotNull);
    final valid = PollDraft([' A ', 'B'], 72);
    expect(valid.options, ['A', 'B']);
    expect(Draft('', Audience.self, {}, poll: valid).error, isNotNull);
    expect(Draft('¿Cuál?', Audience.self, {}, poll: valid).error, isNull);
    final poll = SupabaseFeed.decodePoll({
      'question': '¿Cuál?',
      'closed': false,
      'mine': 'a',
      'options': [
        {'id': 'a', 'label': 'A', 'votes': 2},
        {'id': 'b', 'label': 'B', 'votes': 1},
      ],
    })!;
    expect(poll.total, 3);
    expect(poll.canVote, isFalse);
  });

  testWidgets('votación ofrece opciones y muestra el voto registrado', (
    tester,
  ) async {
    const choices = [
      (id: 'a', label: 'Lunes', votes: 2),
      (id: 'b', label: 'Martes', votes: 1),
    ];
    String? vote;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => PollPanel(
              poll: PostPoll(
                question: '¿Cuándo?',
                options: choices,
                closed: false,
                mine: vote,
              ),
              busy: false,
              onVote: (id) => setState(() => vote = id),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Lunes'));
    await tester.pumpAndSettle();
    expect(vote, 'a');
    expect(find.text('67%'), findsOneWidget);
    expect(find.text('Tu voto está registrado.'), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNothing);
  });
  test(
    'el artículo usa el contrato compartido y permite publicar sin texto',
    () {
      final row = SupabaseFeed.decode({
        'id': '1',
        'author_id': 'a',
        'author_name': 'Ana',
        'body': 'Artículo compartido',
        'published_at': '2026-12-01T01:00:00Z',
        'audience': 'institution',
        'tags': [],
        'listing': {
          'id': 'book',
          'community_id': 'market',
          'title': 'Libro de cálculo',
          'price_cents': 425,
          'status': 'available',
        },
      });
      expect(row.listing, Reader.sampleListing);
      expect(Draft('', Audience.self, {}, listingId: 'book').error, isNull);
    },
  );

  testWidgets('vincula un artículo y conserva referencia si falla el envío', (
    tester,
  ) async {
    final repo = Reader();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          feedRepository.overrideWithValue(repo),
          accountRepository.overrideWithValue(TestAccounts(null)),
        ],
        child: const MaterialApp(home: Scaffold(body: CreateScreen())),
      ),
    );
    final link = find.text('Vincular artículo');
    await tester.scrollUntilVisible(
      link,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(find.text('Libro de cálculo'), findsOneWidget);
    await tester.tap(find.text('Libro de cálculo'));
    await tester.pumpAndSettle();
    final publish = find.text('Publicar');
    await tester.scrollUntilVisible(
      publish,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(publish);
    await tester.pumpAndSettle();
    expect(repo.sent?.listingId, 'book');
    await tester.scrollUntilVisible(
      find.text('Quitar artículo'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Quitar artículo'), findsOneWidget);
  });

  setUpAll(tz.initializeTimeZones);
  test('separar audiencia y etiquetas', () {
    final post = SupabaseFeed.decode({
      'id': '1',
      'author_id': 'a',
      'author_name': 'Ana',
      'body': 'Hola',
      'published_at': '2026-01-01T01:00:00-05:00',
      'audience': 'friends',
      'tags': ['Música'],
    });
    expect(post.audience, Audience.friends);
    expect(post.tags, ['Música']);
    expect(post.publishedAt.hour, 6);
  });
  testWidgets('segunda página y pestañas independientes', (tester) async {
    final repo = Reader();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountRepository.overrideWithValue(TestAccounts(null)),
          feedRepository.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: Scaffold(body: FeedScreen())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Entrada 0'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Ver más'),
      420,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Ver más'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver más'));
    await tester.pumpAndSettle();
    expect(repo.calls, [0, 20]);
    await tester.tap(find.text('Amigos'));
    await tester.pumpAndSettle();
    expect(find.text('Sin publicaciones de amigos'), findsOneWidget);
    await tester.tap(find.text('Guardados'));
    await tester.pumpAndSettle();
    expect(find.text('Aún no tienes guardados'), findsOneWidget);
  });
}
