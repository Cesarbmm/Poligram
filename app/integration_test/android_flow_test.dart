import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poligram/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const password = String.fromEnvironment('POLIGRAM_FIXTURE_PASSWORD');

  testWidgets('login con Auth local y navegación Android', (tester) async {
    expect(
      password,
      isNotEmpty,
      reason: 'Usa una contraseña sintética del seed local.',
    );
    await app.main();
    await tester.pumpAndSettle();
    if (find.byType(NavigationBar).evaluate().isNotEmpty) {
      await tester.tap(find.widgetWithText(NavigationDestination, 'Perfil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Preferencias'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cerrar sesión'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'poligram-fixture-002@epn.edu.ec',
    );
    await tester.enterText(find.byType(TextFormField).at(1), password);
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
  });
}
