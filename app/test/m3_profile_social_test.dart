import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poligram/app/theme/appearance.dart';
import 'package:poligram/features/auth/domain/repositories/account_repository.dart';
import 'package:poligram/features/auth/presentation/providers/account.dart';
import 'package:poligram/features/feed/presentation/providers/feed.dart';
import 'package:poligram/features/profile/domain/repositories/profile_repository.dart';
import 'package:poligram/features/profile/presentation/providers/profile.dart';
import 'package:poligram/features/social/domain/repositories/social_repository.dart';
import 'package:poligram/features/social/presentation/providers/discovery.dart';
import 'package:poligram/main.dart';

import 'navigation_test.dart' show TestAccounts;

const _student = AccountProfile('mine', 'Ana', 'ana_epn', 'career', 4, true);

class _Profiles implements ProfileRepository {
  ProfileDetails own = (
    id: 'mine',
    nickname: 'ana_epn',
    displayName: 'Ana',
    bio: '',
    avatarPath: null,
    coverPath: null,
    careerId: 'career',
    careerName: 'Computación',
    semester: 4,
    discoverable: true,
  );

  late _Social social;
  bool failSave = false;
  final sections = <ProfileSection>[];

  @override
  Future<ProfileDetails?> findProfile(String id) async => switch (id) {
    'mine' => own,
    'juan' when social.blocked => null,
    'juan' => (
      id: 'juan',
      nickname: 'juan_epn',
      displayName: 'Juan Estudiante',
      bio: '',
      avatarPath: null,
      coverPath: null,
      careerId: 'career',
      careerName: 'Computación',
      semester: null,
      discoverable: null,
    ),
    _ => null,
  };

  @override
  Future<void> updateProfile(
    ProfileDetails original,
    ProfileDraft draft,
  ) async {
    if (failSave) throw const FormatException();
    own = (
      id: original.id,
      nickname: draft.nickname,
      displayName: draft.displayName,
      bio: draft.bio,
      avatarPath: original.avatarPath,
      coverPath: original.coverPath,
      careerId: original.careerId,
      careerName: original.careerName,
      semester: original.semester,
      discoverable: draft.discoverable,
    );
  }

  @override
  Future<List<ProfileEntry>> content(
    String id,
    ProfileSection section, {
    required int offset,
    required int limit,
  }) async {
    sections.add(section);
    return [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Social implements SocialRepository {
  static const person = DiscoveryPerson('juan', 'Juan Estudiante', 'juan_epn', [
    'Amistades en común',
  ], careerName: 'Computación');
  bool blocked = false;
  FriendshipState status = FriendshipState.none;
  ExploreFilter? lastFilter;
  final actions = <ConnectionAction>[];

  @override
  Future<List<DiscoveryPerson>> explore(
    ExploreFilter filter, {
    required int limit,
  }) async {
    lastFilter = filter;
    return blocked ? [] : [person];
  }

  @override
  Future<List<DiscoveryPerson>> connections(
    ConnectionList section, {
    required int offset,
    required int limit,
  }) async => section == ConnectionList.blocked && blocked ? [person] : [];

  @override
  Future<FriendshipState> connection(String id) async => status;

  @override
  Future<void> changeConnection(String id, ConnectionAction action) async {
    expect(id, 'juan');
    actions.add(action);
    switch (action) {
      case ConnectionAction.request:
        status = FriendshipState.outgoing;
      case ConnectionAction.cancel:
        status = FriendshipState.none;
      case ConnectionAction.block:
        blocked = true;
        status = FriendshipState.none;
      case ConnectionAction.unblock:
        blocked = false;
      default:
        throw StateError('Acción inesperada');
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<(_Profiles, _Social)> _open(WidgetTester tester, ThemeMode theme) async {
  final social = _Social();
  final profiles = _Profiles()..social = social;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        accountRepository.overrideWithValue(TestAccounts(_student)),
        initialAppearance.overrideWithValue(theme),
        feed.overrideWith((ref) async => []),
        careers.overrideWith(
          (ref) async => [
            const Career(
              'career',
              'science',
              'Ciencias',
              'Computación',
              false,
              levelCount: 9,
            ),
          ],
        ),
        profileRepository.overrideWithValue(profiles),
        socialRepository.overrideWithValue(social),
      ],
      child: const PoligramApp(),
    ),
  );
  await tester.pumpAndSettle();
  return (profiles, social);
}

Finder _screenScroll() => find
    .descendant(
      of: find.byType(ListView).first,
      matching: find.byType(Scrollable),
    )
    .first;

Future<void> _tap(WidgetTester tester, String label) async {
  final finder = find.text(label).last;
  if (find.text(label).evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      find.text(label),
      200,
      scrollable: _screenScroll(),
    );
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Preferencias refleja el nickname guardado en Perfil', (
    tester,
  ) async {
    await _open(tester, ThemeMode.light);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Perfil'));
    await tester.pumpAndSettle();
    await _tap(tester, 'Editar perfil');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nickname'),
      'Ana_Poli',
    );
    await _tap(tester, 'Guardar cambios');
    await tester.tap(find.byTooltip('Preferencias'));
    await tester.pumpAndSettle();
    expect(find.text('@ana_poli'), findsOneWidget);
    expect(find.text('@ana_epn'), findsNothing);
  });

  for (final scale in [1.5, 2.0]) {
    testWidgets('Explorar y Perfil en 320 dp con escala $scale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _open(tester, ThemeMode.dark);
      for (final tab in ['Explorar', 'Perfil']) {
        await tester.tap(find.widgetWithText(NavigationDestination, tab));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await _tap(tester, 'Editar perfil');
      await _tap(tester, 'Guardar cambios');
      expect(find.text('Editar perfil'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'edición propia conserva el borrador ante un fallo y guarda la privacidad',
    (tester) async {
      final (profiles, _) = await _open(tester, ThemeMode.dark);
      await tester.tap(find.widgetWithText(NavigationDestination, 'Perfil'));
      await tester.pumpAndSettle();
      await _tap(tester, 'Editar perfil');
      await tester.scrollUntilVisible(
        find.text('Biografía'),
        200,
        scrollable: _screenScroll(),
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Biografía'),
        'Me interesa el software libre.',
      );
      await _tap(tester, 'Aparecer en Explorar');
      profiles.failSave = true;
      await _tap(tester, 'Guardar cambios');
      expect(find.textContaining('No pudimos completar'), findsOneWidget);
      expect(find.text('Me interesa el software libre.'), findsOneWidget);
      profiles.failSave = false;
      await _tap(tester, 'Guardar cambios');
      expect(profiles.own.discoverable, isFalse);
      expect(find.text('Me interesa el software libre.'), findsOneWidget);
      await _tap(tester, 'Actividad');
      expect(find.text('Sin eventos vigentes'), findsOneWidget);
      await _tap(tester, 'Historial');
      expect(
        profiles.sections,
        containsAllInOrder([ProfileSection.activity, ProfileSection.history]),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'filtra, solicita, cancela, bloquea y desbloquea desde las rutas normales',
    (tester) async {
      final (_, social) = await _open(tester, ThemeMode.light);
      await tester.tap(find.widgetWithText(NavigationDestination, 'Explorar'));
      await tester.pumpAndSettle();
      expect(find.text('Amistades en común'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '@juan');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(social.lastFilter?.query, '@juan');
      await _tap(tester, 'Filtrar por estudios');
      await _tap(tester, 'Unidad académica');
      await _tap(tester, 'Ciencias');
      await _tap(tester, 'Aplicar filtros');
      expect(social.lastFilter?.unitId, 'science');
      await _tap(tester, 'Juan Estudiante');
      expect(find.text('Editar perfil'), findsNothing);
      await _tap(tester, 'Añadir amistad');
      expect(find.text('Solicitud enviada'), findsOneWidget);
      await _tap(tester, 'Cancelar solicitud');
      await _tap(tester, 'Bloquear');
      await _tap(tester, 'Bloquear');
      expect(find.text('Perfil no disponible'), findsOneWidget);
      await tester.tap(find.byTooltip('Atrás'));
      await tester.pumpAndSettle();
      expect(find.text('Juan Estudiante'), findsNothing);
      await _tap(tester, 'Amistades y solicitudes');
      await _tap(tester, 'Bloqueados');
      await _tap(tester, 'Desbloquear');
      expect(find.text('Sin personas bloqueadas'), findsOneWidget);
      expect(social.actions, [
        ConnectionAction.request,
        ConnectionAction.cancel,
        ConnectionAction.block,
        ConnectionAction.unblock,
      ]);
      expect(tester.takeException(), isNull);
    },
  );
}
