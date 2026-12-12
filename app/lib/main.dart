import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tz;

import 'app/router/router.dart';
import 'app/theme/appearance.dart';
import 'app/theme/poligram_theme.dart';
import 'core/config/backend.dart';
import 'features/auth/presentation/providers/account.dart';
import 'shared/widgets/ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tz.initializeTimeZones();
  try {
    final client = await initializeBackend();
    final themeMode = await Appearance.restore();
    final recovery = await AuthJourney.restore(
      hasSession: client.auth.currentSession != null,
    );
    runApp(
      ProviderScope(
        overrides: [
          initialAppearance.overrideWithValue(themeMode),
          initialRecovery.overrideWithValue(recovery),
        ],
        child: const PoligramApp(),
      ),
    );
  } catch (error) {
    runApp(
      MaterialApp(
        theme: poligramTheme(Brightness.light),
        home: Scaffold(
          body: FeatureState(
            'No pudimos iniciar Poligram',
            error is FormatException
                ? error.message
                : 'Revisa la configuración y vuelve a abrir la aplicación.',
          ),
        ),
      ),
    );
  }
}

class PoligramApp extends ConsumerWidget {
  const PoligramApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'Poligram',
    debugShowCheckedModeBanner: false,
    theme: poligramTheme(Brightness.light),
    darkTheme: poligramTheme(Brightness.dark),
    themeMode: ref.watch(appearance),
    themeAnimationDuration:
        (MediaQuery.maybeOf(context)?.disableAnimations ??
            WidgetsBinding
                .instance
                .platformDispatcher
                .accessibilityFeatures
                .disableAnimations)
        ? Duration.zero
        : const Duration(milliseconds: 160),
    locale: const Locale('es', 'EC'),
    supportedLocales: const [Locale('es', 'EC'), Locale('es')],
    localizationsDelegates: [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    routerConfig: ref.watch(router),
  );
}
