import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poligram/features/feed/presentation/screens/feed_screen.dart';
import 'package:poligram/main.dart' as app;
import 'package:poligram/shared/widgets/ui.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('login con Auth local y navegación Android', (tester) async {
    await app.main();
    Future<void> waitFor(Finder finder) async {
      for (var i = 0; i < 48 && finder.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 350));
      }
      expect(finder, findsWidgets);
      await tester.pumpAndSettle();
    }

    await waitFor(
      find.byWidgetPredicate(
        (widget) =>
            widget is NavigationBar ||
            (widget is Text && widget.data == 'Iniciar sesión'),
      ),
    );
    if (find.byType(NavigationBar).evaluate().isNotEmpty) {
      await tester.tap(find.widgetWithText(NavigationDestination, 'Perfil'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Preferencias'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cerrar sesión'));
      await waitFor(find.text('Iniciar sesión'));
    }
    await tester.ensureVisible(find.text('Iniciar sesión'));
    await tester.tap(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).first,
      'fuera@example.invalid',
    );
    await tester.pumpAndSettle();
    expect(find.text('Ingresa un correo @epn.edu.ec.'), findsOneWidget);
    await tester.tap(find.byTooltip('Mostrar contraseña'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Ocultar contraseña'), findsOneWidget);
    await tester.tap(find.byTooltip('Ocultar contraseña'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'poligram-fixture-002@epn.edu.ec',
    );
    // Receive the seed password at runtime from the Android keyboard.
    // A dart-define would compile it into the test APK.
    final field = find.byType(TextFormField).at(1);
    await tester.ensureVisible(field);
    await tester.tap(field);
    await tester.pumpAndSettle();
    final input = tester.widget<TextFormField>(field).controller!;
    debugPrint('POLIGRAM_M1_PASSWORD_INPUT_READY');
    for (var i = 0; i < 180 && input.text.length < 12; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    await tester.pump(const Duration(seconds: 2));
    expect(input.text.length, greaterThanOrEqualTo(12));
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    final submit = find.widgetWithText(FilledButton, 'Entrar');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    for (
      var attempt = 0;
      attempt < 40 && find.byType(NavigationBar).evaluate().isEmpty;
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(find.byType(NavigationBar), findsOneWidget);
    // Follow an actual author from the seeded feed, then return to Inicio.
    final cards = find.byType(PostCard);
    await waitFor(cards);
    final author = tester.widget<PostCard>(cards.first).post.author;
    final avatar = find.descendant(
      of: cards.first,
      matching: find.byType(StudentAvatar),
    );
    await tester.ensureVisible(avatar);
    await tester.tap(avatar);
    await waitFor(find.text('Publicaciones'));
    expect(find.text(author), findsWidgets);
    await tester.tap(find.byTooltip('Atrás'));
    await waitFor(cards);
    for (final (tab, index) in [
      ('Explorar', 1),
      ('Crear', 2),
      ('Comunidad', 3),
      ('Perfil', 4),
      ('Inicio', 0),
    ]) {
      await tester.tap(find.widgetWithText(NavigationDestination, tab));
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        index,
      );
    }
    await tester.tap(find.widgetWithText(NavigationDestination, 'Perfil'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Preferencias'));
    await tester.pumpAndSettle();
    for (final mode in ['Oscuro', 'Claro', 'Sistema']) {
      await tester.tap(find.text(mode));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      if (mode != 'Sistema') {
        expect(
          Theme.of(tester.element(find.text(mode))).brightness,
          mode == 'Oscuro' ? Brightness.dark : Brightness.light,
        );
      }
    }
    await tester.tap(find.text('Mis intereses'));
    await waitFor(find.text('Guardar intereses'));
    await waitFor(find.text('Sugeridos para ti'));
    expect(find.textContaining('seleccionado'), findsOneWidget);
    await tester.tap(find.byTooltip('Atrás'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cerrar sesión'));
    await waitFor(find.text('Iniciar sesión'));
  });
}
