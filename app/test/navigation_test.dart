import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poligram/app/theme/appearance.dart';
import 'package:poligram/features/auth/domain/repositories/account_repository.dart';
import 'package:poligram/features/auth/presentation/providers/account.dart';
import 'package:poligram/features/feed/presentation/providers/feed.dart';
import 'package:poligram/features/profile/presentation/providers/profile.dart';
import 'package:poligram/features/social/presentation/providers/discovery.dart';
import 'package:poligram/features/communities/presentation/providers/communities.dart';
import 'package:poligram/main.dart';

class TestAccounts implements AccountRepository {
  TestAccounts(this.profile);
  final AccountProfile? profile;

  @override
  Future<AccountSnapshot> loadAccount() async =>
      AccountSnapshot(profile?.stage ?? AccountStage.signedOut, profile);

  @override
  Stream<void> get authChanges => Stream<void>.multi((controller) {
    controller.add(null);
    controller.close();
  });

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('bienvenida, login, registro y error de dominio', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [accountRepository.overrideWithValue(TestAccounts(null))],
        child: const PoligramApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();
    expect(find.text('Inicia sesión'), findsOneWidget);
    await tester.tap(find.text('Crear cuenta'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).first,
      'correo@example.invalid',
    );
    await tester.ensureVisible(find.text('Enviar código'));
    await tester.tap(find.text('Enviar código'));
    await tester.pumpAndSettle();
    expect(find.text('Ingresa un correo @epn.edu.ec.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pestañas, rutas de cabecera y renderizado oscuro', (
    tester,
  ) async {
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
          initialAppearance.overrideWithValue(ThemeMode.dark),
          feed.overrideWith((ref) async => []),
          explorePeople.overrideWith((ref, filters) async => []),
          communitiesDirectory.overrideWith((ref, key) async => []),
          profileDetails.overrideWith(
            (ref, id) async => (
              id: id,
              nickname: 'estudiante',
              displayName: 'Estudiante',
              bio: '',
              avatarPath: null,
              coverPath: null,
              careerId: 'career',
              careerName: 'Computación',
              semester: 4,
              discoverable: true,
            ),
          ),
          profileContent.overrideWith((ref, page) async => []),
        ],
        child: const PoligramApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tu inicio está vacío'), findsOneWidget);
    expect(
      Theme.of(tester.element(find.text('Tu inicio está vacío'))).brightness,
      Brightness.dark,
    );
    await tester.tap(find.byTooltip('Mensajes'));
    await tester.pumpAndSettle();
    expect(find.textContaining('conversaciones en la app'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Notificaciones'));
    await tester.pumpAndSettle();
    expect(find.textContaining('historial de avisos'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    for (final (tab, content) in [
      ('Explorar', 'Aún no hay sugerencias'),
      ('Crear', 'Creación de publicaciones'),
      ('Comunidad', 'Comunidades'),
      ('Perfil', 'Estudiante'),
    ]) {
      await tester.tap(find.widgetWithText(NavigationDestination, tab));
      await tester.pumpAndSettle();
      expect(find.text(content), findsOneWidget);
    }
    await tester.tap(find.byTooltip('Preferencias'));
    await tester.pumpAndSettle();
    expect(find.text('Oscuro'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
