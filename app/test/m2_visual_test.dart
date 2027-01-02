import 'dart:io';
import 'dart:ui' as ui;

import 'package:poligram/features/communities/presentation/providers/events.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poligram/app/theme/appearance.dart';
import 'package:poligram/app/theme/poligram_theme.dart';
import 'package:poligram/features/auth/domain/repositories/account_repository.dart';
import 'package:poligram/features/auth/presentation/providers/account.dart';
import 'package:poligram/features/communities/domain/repositories/community_repository.dart';
import 'package:poligram/features/feed/domain/repositories/feed_repository.dart';
import 'package:poligram/features/feed/presentation/providers/feed.dart';
import 'package:poligram/main.dart';
import 'package:timezone/data/latest.dart' as tz;

import 'navigation_test.dart' show TestAccounts;
import 'm2_feed_test.dart' show Reader, EventsForTest, EventManagementForTest;

class Campus extends Reader {
  @override
  Future<String> publish(Draft draft) async {
    sent = draft;
    posts.insert(
      0,
      FeedPost(
        id: 'nuevo',
        authorId: 'self',
        author: 'Estudiante',
        body: draft.body,
        publishedAt: DateTime.utc(2026, 12, 15),
        audience: draft.audience,
      ),
    );
    return 'nuevo';
  }

  @override
  Future<void> editPost(String id, String body) async {
    final index = posts.indexWhere((p) => p.id == id && p.authorId == 'self');
    if (index < 0) throw StateError('No autorizado');
    final old = posts[index];
    posts[index] = FeedPost(
      id: old.id,
      authorId: old.authorId,
      author: old.author,
      body: body,
      publishedAt: old.publishedAt,
      audience: old.audience,
    );
  }

  @override
  Future<List<CommunityChoice>> memberships() async => [
    (id: 'club', name: 'Club de lectura'),
  ];

  @override
  Future<void> interact(String id, PostAction action, String value) async {
    if (action == PostAction.comment) {
      replies.add((
        author: 'Estudiante',
        text: value,
        createdAt: DateTime.utc(2026, 12, 15),
      ));
    } else {
      await super.interact(id, action, value);
    }
  }

  final posts = [
    FeedPost(
      id: 'uno',
      authorId: 'ana',
      author: 'Ana Torres',
      body: '¿Alguien se apunta a estudiar cálculo mañana? Nos vemos a las 10 en la biblioteca central.',
      publishedAt: DateTime.utc(2026, 12, 14, 15, 30),
      tags: const ['Matemática', 'Grupos de estudio'],
    ),
    FeedPost(
      id: 'dos',
      authorId: 'leo',
      author: 'Leo Salas',
      body: '¡Trae tu primer proyecto de robótica! El taller está abierto a todas las carreras.',
      publishedAt: DateTime.utc(2026, 12, 13, 18),
      audience: Audience.friends,
      eventId: 'taller',
      event: (
        id: 'taller',
        communityId: 'club',
        title: 'Taller de robótica',
        location: 'Laboratorio 3',
        startsAt: DateTime.utc(2026, 12, 18, 20),
        endsAt: DateTime.utc(2026, 12, 18, 22),
        capacity: 30,
        status: EventStatus.scheduled,
      ),
    ),
  ];
  final replies = <Comment>[
    (
      author: 'Mateo Ruiz',
      text: '¡Voy! Llevo los ejercicios de integrales.',
      createdAt: DateTime.utc(2026, 12, 14, 16),
    ),
    (
      author: 'Ana Torres',
      text: 'Perfecto, nos vemos en el segundo piso.',
      createdAt: DateTime.utc(2026, 12, 14, 16, 10),
    ),
  ];
  @override
  Future<List<FeedPost>> rankedFeed({
    int limit = 20,
    int offset = 0,
    String? snapshot,
    FeedSection section = FeedSection.recommended,
  }) async => posts.toList();
  @override
  Future<FeedPost?> findPost(String id) async =>
      posts.firstWhere((p) => p.id == id);
  @override
  Future<Activity> activity(String id) async => Activity(
    comments: id == 'uno' ? replies.length : 0,
    reactions: id == 'uno' ? 8 : 3,
    mine: id == 'uno' ? Reaction.support : null,
    saved: id == 'dos',
  );
  @override
  Future<List<Comment>> comments(String id, int limit) async =>
      replies.reversed.take(limit).toList();
}

Future<void> capture(WidgetTester tester, String name) async {
  final folder = Platform.environment['M2_CAPTURES'];
  if (folder == null) return;
  await tester.pumpAndSettle();
  for (final element in find.byType(Image).evaluate()) {
    final widget = element.widget as Image;
    await tester.runAsync(() => precacheImage(widget.image, element));
  }
  await tester.pumpAndSettle();
  final box = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('capture')),
  );
  await tester.runAsync(() async {
    final image = await box.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(folder).create(recursive: true);
    await File('$folder/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> showCampus(
  WidgetTester tester,
  ThemeMode mode,
  Campus repo, {
  CommunityEventsRepository? events,
}) async {
  const profile = AccountProfile(
    'self',
    'Estudiante',
    'estudiante',
    'career',
    4,
    true,
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        accountRepository.overrideWithValue(TestAccounts(profile)),
        initialAppearance.overrideWithValue(mode),
        feedRepository.overrideWithValue(repo),
        if (events != null) communityEventsRepository.overrideWithValue(events),
        if (events is EventsForTest)
          eventManagementRepository.overrideWithValue(
            EventManagementForTest(events),
          ),
        interests.overrideWith(
          (_) async => const [
            Interest('1', 'Matemática', 'academic'),
            Interest('2', 'Programación', 'academic'),
            Interest('3', 'Música', 'culture'),
          ],
        ),
      ],
      child: const RepaintBoundary(
        key: ValueKey('capture'),
        child: PoligramApp(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    tz.initializeTimeZones();
    for (final (family, asset) in [
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
      ('Roboto', 'assets/fonts/dmsans.ttf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
    }
  });
  testWidgets('solo el autor puede abrir el editor, cancelar o guardar', (
    tester,
  ) async {
    final repo = Campus();
    repo.posts.insert(
      0,
      FeedPost(
        id: 'propia',
        authorId: 'self',
        author: 'Estudiante',
        body: 'Texto original',
        publishedAt: DateTime.utc(2026, 12, 15),
      ),
    );
    await showCampus(tester, ThemeMode.dark, repo);
    expect(find.byTooltip('Editar publicación'), findsOneWidget);
    await tester.tap(find.byTooltip('Editar publicación'));
    await tester.pumpAndSettle();
    expect(find.text('Texto original'), findsWidgets);
    await tester.enterText(find.byType(TextField), 'Cambio cancelado');
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(repo.posts.first.body, 'Texto original');
    await tester.tap(find.byTooltip('Editar publicación'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Texto actualizado');
    await tester.tap(find.text('Guardar cambios'));
    await tester.pumpAndSettle();
    expect(repo.posts.first.body, 'Texto actualizado');
    expect(find.text('Texto actualizado'), findsOneWidget);
  });

  testWidgets('el anuncio de un evento abre su detalle por identificador', (
    tester,
  ) async {
    final repo = Campus();
    await showCampus(tester, ThemeMode.light, repo, events: EventsForTest());
    final open = find.text('Ver evento');
    await tester.scrollUntilVisible(
      open.hitTestable(),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(open);
    await tester.pumpAndSettle();
    expect(find.text('Taller de lectura'), findsOneWidget);
    expect(find.text('Encuentro literario'), findsOneWidget);
  });

  testWidgets('publicar con temas conserva la audiencia y abre el detalle', (
    tester,
  ) async {
    final repo = Campus();
    await showCampus(tester, ThemeMode.light, repo);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Crear'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Nueva propuesta');
    Future<void> choose(String label) async {
      final item = find.text(label).first;
      await tester.ensureVisible(item);
      await tester.pumpAndSettle();
      await tester.tap(item);
      await tester.pumpAndSettle();
    }

    await choose('Comunidad');
    await choose('Club de lectura');
    await choose('Solo amigos');
    await choose('Etiquetas de interés');
    await choose('Música');
    await choose('Publicar');
    expect(repo.sent?.tags, {'3'});
    expect(repo.sent?.audience, Audience.friends);
    expect(repo.sent?.communityId, isNull);
    expect(find.text('Nueva propuesta'), findsOneWidget);
    expect(find.text('Publicación'), findsOneWidget);
  });
  test('contraste de texto normal de M2 en ambas superficies', () {
    for (final brightness in Brightness.values) {
      final theme = poligramTheme(brightness);
      final c = theme.colorScheme;
      for (final (ink, surface) in [
        for (final bg in [theme.scaffoldBackgroundColor, c.surface]) ...[
          (c.onSurface, bg),
          (c.onSurfaceVariant, bg),
          (c.primary, bg),
          (c.error, bg),
        ],
        (c.onPrimary, c.primary),
        (c.onPrimaryContainer, c.primaryContainer),
      ]) {
        final a = ink.computeLuminance() + .05;
        final b = surface.computeLuminance() + .05;
        expect(
          a > b ? a / b : b / a,
          greaterThanOrEqualTo(4.5),
          reason: '$ink en $surface',
        );
      }
    }
  });
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final scale in [1.5, 2.0]) {
      testWidgets('320 × 568, teclado y texto $scale en ${mode.name}', (
        t,
      ) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(320, 568);
        t.platformDispatcher.textScaleFactorTestValue = scale;
        t.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearAllTestValues);
        await showCampus(t, mode, Campus());
        final body = find.textContaining('estudiar cálculo').first;
        await t.ensureVisible(body);
        await t.pumpAndSettle();
        await t.tap(body);
        await t.pumpAndSettle();
        expect(find.text('Publicación'), findsOneWidget);
        Future<void> type() async {
          final field = find.byType(TextField).first;
          await t.ensureVisible(field);
          await t.pumpAndSettle();
          t.view.viewInsets = const FakeViewPadding(bottom: 250);
          await t.enterText(field, 'Grupo de estudio');
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
          t.view.resetViewInsets();
          await t.pumpAndSettle();
        }

        await type();
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await t.tap(find.byIcon(Icons.add_box_outlined));
        await t.pumpAndSettle();
        await type();
        await t.scrollUntilVisible(
          find.text('Publicar'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await t.pumpAndSettle();
        expect(
          t.getSize(find.byType(FilledButton).last).height,
          greaterThanOrEqualTo(48),
        );
        expect(t.takeException(), isNull);
      });
    }
  }
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('Inicio, detalle y crear en ${mode.name}', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await showCampus(tester, mode, Campus());
      expect(find.text('Ana Torres'), findsWidgets);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await capture(tester, 'inicio-${mode.name}');
      await tester.tap(find.textContaining('estudiar cálculo').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('integrales'), findsOneWidget);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await capture(tester, 'detalle-${mode.name}');
      await tester.enterText(find.byType(TextField).first, 'Cuenten conmigo');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Enviar comentario'));
      await tester.pumpAndSettle();
      expect(find.text('Cuenten conmigo'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        isEmpty,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(NavigationDestination, 'Crear'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).first,
        '¿Quién se anima a formar un grupo de estudio para el parcial de cálculo?',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await capture(tester, 'crear-${mode.name}');
    });
  }
}
