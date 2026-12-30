import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poligram/app/router/router.dart';
import 'package:poligram/app/theme/appearance.dart';
import 'package:poligram/app/theme/poligram_theme.dart';
import 'package:poligram/features/auth/data/catalog.dart';
import 'package:poligram/features/auth/domain/repositories/account_repository.dart';
import 'package:poligram/features/auth/domain/repositories/progress_repository.dart';
import 'package:poligram/features/auth/presentation/providers/account.dart';
import 'package:poligram/features/auth/presentation/providers/preview.dart';
import 'package:poligram/features/auth/presentation/widgets/art.dart';
import 'package:poligram/features/auth/presentation/widgets/entry_theme.dart';
import 'package:poligram/features/feed/presentation/providers/feed.dart';
import 'package:poligram/features/profile/presentation/providers/profile.dart';
import 'package:poligram/features/social/presentation/providers/discovery.dart';
import 'package:poligram/main.dart';

class Memory implements ProgressRepository {
  Journey? pending;
  ProfileDraft? draft;
  bool recovery = false;
  @override
  Future<void> challenge(Journey? journey) async {
    pending = journey;
  }

  @override
  Future<void> recovering(bool active) async {
    recovery = active;
  }

  @override
  Future<Journey> restore({required bool hasSession}) async =>
      hasSession ? Journey(recovery: recovery) : pending ?? const Journey();
  @override
  Future<ProfileDraft> readDraft(String id) async =>
      draft ?? const ProfileDraft();
  @override
  Future<void> writeDraft(String id, ProfileDraft? value) async {
    draft = value;
  }
}

class Accounts implements AccountRepository {
  Accounts([this.profile]);
  AccountProfile? profile;
  bool offline = false;
  int registrations = 0;
  int sends = 0;
  String? verified;
  Set<String> topics = {};
  Completer<void>? gate;
  @override
  Future<AccountSnapshot> loadAccount() async =>
      AccountSnapshot(profile?.stage ?? AccountStage.signedOut, profile);
  @override
  Stream<void> get authChanges => const Stream.empty();
  @override
  Future<void> register(String email, String password) async {
    registrations++;
    if (gate != null) await gate!.future;
    if (offline) throw TimeoutException('sin conexión');
  }

  @override
  Future<void> sendCode(String email, CodePurpose purpose) async {
    sends++;
  }

  @override
  Future<void> verifyCode(
    String email,
    String code,
    CodePurpose purpose,
  ) async {
    if (offline) throw TimeoutException('sin conexión');
    verified = code;
  }

  @override
  Future<bool> nicknameAvailable(String nickname) async =>
      nickname != 'ocupado';
  @override
  Future<void> saveIdentity(String displayName, String nickname) async {
    profile = AccountProfile(
      'id',
      displayName,
      nickname,
      profile?.careerId,
      profile?.semester,
      false,
    );
  }

  @override
  Future<void> saveAcademics(String careerId, int? semester) async {
    profile = AccountProfile(
      'id',
      profile!.displayName,
      profile!.nickname,
      careerId,
      semester,
      false,
    );
  }

  @override
  Future<void> saveInterests(Set<String> ids, {required bool complete}) async {
    topics = ids;
    if (complete) {
      profile = AccountProfile(
        'id',
        profile!.displayName,
        profile!.nickname,
        profile!.careerId,
        profile!.semester,
        true,
      );
    }
  }

  @override
  Future<List<Career>> loadCareers() async => const [
    Career(
      'a',
      '1',
      'Facultad A',
      'Carrera A',
      false,
      levelCount: 9,
      previousLevelCount: 10,
    ),
    Career(
      'b',
      '2',
      'Facultad B',
      'Carrera B',
      true,
      levelCount: 5,
      weights: {'a': 100},
    ),
  ];
  @override
  Future<List<Interest>> loadInterests() async => const [
    Interest('a', 'Robótica', 'academic'),
    Interest('b', 'Música', 'culture'),
    Interest('c', 'Fútbol', 'sports'),
    Interest('d', 'Proyectos estudiantiles', 'campus'),
  ];
  @override
  Future<Set<String>> loadSelectedInterests(String profileId) async => topics;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> launch(
  WidgetTester t,
  Accounts accounts,
  Memory memory, {
  Journey? journey,
  bool large = false,
  bool local = false,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = large ? const Size(320, 568) : const Size(390, 844);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        accountRepository.overrideWithValue(accounts),
        allowPreview.overrideWithValue(local),
        progressRepository.overrideWithValue(memory),
        currentTime.overrideWithValue(t.binding.clock.now),
        initialJourney.overrideWithValue(journey ?? const Journey()),
        initialAppearance.overrideWithValue(
          large ? ThemeMode.dark : ThemeMode.light,
        ),
        feed.overrideWith((ref) async => []),
        explorePeople.overrideWith((ref, filters) async => []),
        profileDetails.overrideWith((ref, id) async {
          final profile = ref.watch(account).value!.profile!;
          return (
            id: id,
            nickname: profile.nickname!,
            displayName: profile.displayName!,
            bio: '',
            avatarPath: null,
            coverPath: null,
            careerId: profile.careerId!,
            careerName: '',
            semester: profile.semester,
            discoverable: true,
          );
        }),
        profileContent.overrideWith((ref, page) async => []),
      ],
      child: const PoligramApp(),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> tap(WidgetTester t, String label) async {
  final item = find.text(label).last;
  await t.ensureVisible(item);
  await t.pumpAndSettle();
  await t.tap(item);
  await t.pumpAndSettle();
}

void main() {
  const email = 'poligram-test@epn.edu.ec';
  const empty = AccountProfile('id', null, null, null, null, false);
  const academic = AccountProfile('id', 'Luna', 'luna', 'b', 2, false);

  test('planes, pesos y catálogo de la vista previa', () {
    final catalog = PreviewCatalog();
    expect(catalog.careers.length, 30);
    final ids = catalog.interests.map((i) => i.id).toSet();
    expect(ids.length, catalog.interests.length);
    for (final plan in catalog.careers) {
      expect(plan.accepts(null), isTrue);
      expect(plan.accepts(0), isTrue);
      expect(plan.accepts(-1), isFalse);
      expect(plan.levelCount, plan.unitId == 'ESFOT' ? 5 : 9);
      expect(plan.accepts(plan.levelCount), isTrue);
      expect(
        plan.accepts((plan.previousLevelCount ?? plan.levelCount) + 1),
        isFalse,
      );
      final suggestions = plan.suggestions(catalog.interests);
      expect(suggestions.length, inInclusiveRange(6, 8));
      expect(suggestions.map((i) => i.id).toSet(), plan.weights.keys.toSet());
    }
    final computing = catalog.careers.singleWhere((c) => c.id == 'computacion');
    expect(computing.suggestions(catalog.interests).map((i) => i.name), [
      'Inteligencia artificial',
      'Programación',
      'Ciencia de datos',
      'Ciberseguridad',
      'Redes',
      'Algoritmos',
    ]);
    expect(
      ids,
      containsAll([
        'musica',
        'lectura',
        'futbol',
        'cocina',
        'cine',
        'videojuegos',
      ]),
    );
  });

  testWidgets(
    'Nivelación persiste como cero y cambiar de plan borra el nivel',
    (t) async {
      final repo = Accounts(
        const AccountProfile('id', 'Luna', 'luna', 'a', 9, false),
      );
      await launch(t, repo, Memory());
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await tap(t, 'Facultad o unidad académica');
      await tap(t, 'Facultad B');
      await tap(t, 'Carrera');
      await tap(t, 'Carrera B (dual)');
      expect(find.text('Sin especificar'), findsOneWidget);
      await tap(t, 'Nivel referencial (opcional)');
      expect(find.text('5'), findsOneWidget);
      expect(find.text('6'), findsNothing);
      await tap(t, 'Nivelación');
      await tap(t, 'Continuar');
      expect(repo.profile?.semester, 0);
      expect(find.text('Sugeridos para ti'), findsOneWidget);
      expect(find.text('Robótica'), findsOneWidget);
      expect(find.text('0 seleccionados'), findsOneWidget);
      await tap(t, 'Robótica');
      await tap(t, 'Música');
      await tap(t, 'Continuar');
      expect(repo.topics, {'a', 'b'});
    },
  );

  testWidgets('contraste de texto en acceso, onboarding y preferencias', (
    t,
  ) async {
    void check(Color ink, Color fill) {
      final a = ink.computeLuminance() + .05, b = fill.computeLuminance() + .05;
      expect(
        a > b ? a / b : b / a,
        greaterThanOrEqualTo(4.5),
        reason: '$ink en $fill',
      );
    }

    for (final scene in Scene.values) {
      check(scene.ink, scene.color);
    }
    for (final brightness in Brightness.values) {
      final base = poligramTheme(brightness);
      await t.pumpWidget(
        Theme(
          data: base,
          child: const EntryTheme(child: SizedBox()),
        ),
      );
      final entry = Theme.of(t.element(find.byType(SizedBox)));
      for (final theme in [base, entry]) {
        final colors = theme.colorScheme;
        for (final ink in [
          colors.onSurfaceVariant,
          colors.onSurface,
          colors.primary,
          colors.error,
          theme.extension<PoligramColors>()!.success,
        ]) {
          check(ink, theme.scaffoldBackgroundColor);
          check(ink, colors.surface);
        }
        check(colors.onPrimary, colors.primary);
        check(colors.onSurfaceVariant, colors.surfaceContainer);
      }
      final style = entry.filledButtonTheme.style!;
      for (final states in [
        <WidgetState>{},
        {WidgetState.disabled},
      ]) {
        check(
          style.foregroundColor!.resolve(states)!,
          style.backgroundColor!.resolve(states)!,
        );
      }
    }
  });

  test('nivel opcional y host de previsualización', () {
    expect(
      const AccountProfile('x', 'Ana', 'ana', 'fis', null, false).stage,
      AccountStage.interests,
    );
    expect(
      const AccountProfile('x', 'Ana', 'ana', null, 3, false).stage,
      AccountStage.academics,
    );
    expect(isLocalPreviewHost('http://10.0.2.2:54321'), isTrue);
    expect(isLocalPreviewHost('https://127.0.0.1.example.com'), isFalse);
    expect(isLocalPreviewHost('https://example.com'), isFalse);
  });

  testWidgets('mantener cinco segundos abre una vista aislada y cancelable', (
    t,
  ) async {
    final real = Accounts();
    final store = Memory();
    await launch(t, real, store, local: true);
    Future<void> hold(int ms) async {
      final g = await t.startGesture(t.getCenter(find.text('Crear cuenta')));
      await t.pump(Duration(milliseconds: ms));
      await g.up();
      await t.pumpAndSettle();
    }

    await hold(4999);
    expect(find.text('Iniciar sesión'), findsOneWidget);
    await hold(5000);
    expect(find.text('Vista previa'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).first, 'Luna');
    await t.enterText(find.byType(TextFormField).last, 'luna');
    await tap(t, 'Continuar');
    await tap(t, 'Facultad o unidad académica');
    await t.scrollUntilVisible(
      find.text('Facultad de Ingeniería de Sistemas'),
      160,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .last,
    );
    await tap(t, 'Facultad de Ingeniería de Sistemas');
    await tap(t, 'Carrera');
    await tap(t, 'Software');
    await tap(t, 'Nivel referencial (opcional)');
    await t.scrollUntilVisible(
      find.text('10 · Plan anterior'),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    await tap(t, '10 · Plan anterior');
    await tap(t, 'Continuar');
    await tap(t, 'Música');
    await tap(t, 'Continuar');
    expect(find.text('¡Todo está listo!'), findsOneWidget);
    expect(find.text('Ir a Inicio'), findsNothing);
    await tap(t, 'Volver a la bienvenida');
    expect(find.text('Iniciar sesión'), findsOneWidget);
    expect(store.draft, isNull);
    expect(real.registrations, 0);
    expect(real.profile, isNull);
    expect(real.topics, isEmpty);
    await hold(5200);
    expect(find.text('Luna'), findsNothing);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await tap(t, 'Crear cuenta');
    expect(find.text('Crea tu cuenta'), findsOneWidget);
  });

  test('se puede corregir una etapa previa sin adelantar etapas', () {
    expect(
      accountRedirect(
        '/onboarding/identidad',
        AccountStage.interests,
        recovery: false,
      ),
      isNull,
    );
    expect(
      accountRedirect(
        '/onboarding/intereses',
        AccountStage.identity,
        recovery: false,
      ),
      '/onboarding/identidad',
    );
    expect(
      accountRedirect(
        '/inicio',
        AccountStage.signedOut,
        recovery: false,
        pending: true,
      ),
      '/bienvenida',
    );
    expect(
      accountRedirect(
        '/cargando',
        AccountStage.signedOut,
        recovery: false,
        pending: true,
      ),
      '/verificar',
    );
    expect(
      accountRedirect('/onboarding/listo', AccountStage.ready, recovery: false),
      '/inicio',
    );
  });

  testWidgets('registro, bloqueo de envíos dobles, conexión, OTP y reenvío', (
    t,
  ) async {
    final repo = Accounts()
      ..gate = Completer()
      ..offline = true;
    final memory = Memory();
    await launch(t, repo, memory);
    await tap(t, 'Crear cuenta');
    final fields = find.byType(TextFormField);
    await t.enterText(fields.first, email);
    expect(
      t.widget<TextField>(find.byType(TextField).last).autofillHints,
      contains(AutofillHints.newPassword),
    );
    await t.enterText(fields.last, 'corta');
    await tap(t, 'Enviar código');
    expect(repo.registrations, 0);
    await t.enterText(fields.last, 'clave de prueba local');
    await t.tap(find.text('Enviar código'));
    await t.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(repo.registrations, 1);
    repo.gate!.complete();
    await t.pumpAndSettle();
    expect(find.textContaining('Revisa tu conexión'), findsOneWidget);
    repo.offline = false;
    await tap(t, 'Enviar código');
    expect(memory.pending?.email, email);
    expect(find.textContaining('Reenviar en'), findsOneWidget);
    await t.pump(const Duration(seconds: 16));
    await tap(t, 'Reenviar código');
    expect(repo.sends, 1);
    await launch(t, repo, memory, journey: memory.pending);
    expect(find.text('Verifica tu correo'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Código de verificación de seis dígitos')),
      findsOneWidget,
    );
    expect(t.widget<TextField>(find.byType(TextField)).autofillHints, [
      AutofillHints.oneTimeCode,
    ]);
    await t.enterText(find.byType(TextField), '12 34-56');
    await tap(t, 'Verificar');
    expect(repo.verified, '123456');
    expect(memory.pending, isNull);
  });

  testWidgets(
    'un fallo de recuperación no desbloquea la cuenta ni pierde el envío',
    (t) async {
      final repo = Accounts()..offline = true;
      final memory = Memory();
      await launch(t, repo, memory);
      await tap(t, 'Iniciar sesión');
      await tap(t, 'Olvidé mi contraseña');
      await t.enterText(find.byType(TextFormField), email);
      await tap(t, 'Enviar código');
      await t.enterText(find.byType(TextField), '987654');
      await tap(t, 'Verificar');
      expect(memory.recovery, isFalse);
      expect(memory.pending?.purpose, CodePurpose.recovery);
      await tap(t, 'Cambiar correo');
      expect(memory.pending, isNull);
      expect(find.text('Recupera tu acceso'), findsOneWidget);
    },
  );

  testWidgets('nickname, carrera dependiente, volver, interrumpir, finalizar', (
    t,
  ) async {
    final repo = Accounts(empty);
    final memory = Memory();
    await launch(t, repo, memory);
    final fields = find.byType(TextFormField);
    await t.enterText(fields.first, 'Luna');
    await t.enterText(fields.last, 'ocupado');
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.pumpAndSettle();
    expect(find.textContaining('ya está en uso'), findsOneWidget);
    await t.enterText(fields.last, 'luna');
    await t.pumpAndSettle();
    await tap(t, 'Continuar');
    await tap(t, 'Facultad o unidad académica');
    await tap(t, 'Facultad A');
    await tap(t, 'Carrera');
    await tap(t, 'Carrera A');
    await tap(t, 'Facultad o unidad académica');
    await tap(t, 'Facultad B');
    expect(find.text('Carrera A'), findsNothing);
    await tap(t, 'Carrera');
    await tap(t, 'Carrera B (dual)');
    await tap(t, 'Nivel referencial (opcional)');
    await tap(t, '2');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Luna'), findsOneWidget);
    await tap(t, 'Continuar');
    expect(find.text('Carrera B (dual)'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    await tap(t, 'Nivel referencial (opcional)');
    await tap(t, 'Sin especificar');
    await tap(t, 'Continuar');
    expect(repo.profile?.careerId, 'b');
    expect(repo.profile?.semester, isNull);
    await tap(t, 'Música');
    await launch(t, repo, memory);
    expect(find.text('1 seleccionado'), findsOneWidget);
    await tap(t, 'Continuar');
    expect(repo.topics, {'b'});
    expect(memory.draft, isNull);
    await tap(t, 'Ir a Inicio');
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('reanuda un código vencido y permite cambiar de correo', (
    t,
  ) async {
    final pending = Journey(
      email: email,
      purpose: CodePurpose.registration,
      sentAt: t.binding.clock.now().subtract(const Duration(minutes: 11)),
    );
    final memory = Memory()..pending = pending;
    await launch(t, Accounts(), memory, journey: pending);
    expect(find.textContaining('El código venció'), findsOneWidget);
    await tap(t, 'Cambiar correo');
    expect(find.text('Crea tu cuenta'), findsOneWidget);
    expect(find.text(email), findsOneWidget);
    expect(memory.pending, isNull);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Iniciar sesión'), findsOneWidget);
  });

  testWidgets('editar intereses guarda sin reiniciar el onboarding', (t) async {
    final repo = Accounts(
      const AccountProfile('id', 'Luna', 'luna', 'b', 2, true),
    )..topics = {'a'};
    await launch(t, repo, Memory());
    await t.tap(find.widgetWithText(NavigationDestination, 'Perfil'));
    await t.pumpAndSettle();
    await tap(t, 'Preferencias');
    await tap(t, 'Mis intereses');
    expect(find.text('1 seleccionado'), findsOneWidget);
    await tap(t, 'Música');
    await tap(t, 'Guardar intereses');
    expect(repo.topics, {'a', 'b'});
    expect(find.text('Apariencia'), findsOneWidget);
    await tap(t, 'Mis intereses');
    expect(find.text('2 seleccionados'), findsOneWidget);
  });

  testWidgets('bienvenida compacta, etiquetas y áreas táctiles Android', (
    t,
  ) async {
    t.view.padding = const FakeViewPadding(top: 24, bottom: 48);
    t.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
    await launch(t, Accounts(), Memory(), large: true);
    expect(t.getBottomRight(find.text('Crear cuenta')).dy, lessThan(520));
    await expectLater(t, meetsGuideline(androidTapTargetGuideline));
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    await tap(t, 'Iniciar sesión');
    expect(find.bySemanticsLabel(RegExp('Correo institucional')), findsWidgets);
    expect(
      t.widget<TextField>(find.byType(TextField).first).autofillHints,
      contains(AutofillHints.username),
    );
    expect(
      t.widget<TextField>(find.byType(TextField).last).autofillHints,
      contains(AutofillHints.password),
    );
    await expectLater(t, meetsGuideline(androidTapTargetGuideline));
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
  });

  testWidgets('OTP y preferencias a 200 %, con acciones accesibles', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearAllTestValues);
    final journey = Journey(
      email: email,
      purpose: CodePurpose.registration,
      sentAt: t.binding.clock.now(),
    );
    final memory = Memory()..pending = journey;
    await launch(t, Accounts(), memory, large: true, journey: journey);
    t.view.viewInsets = const FakeViewPadding(bottom: 250);
    await t.enterText(find.byType(TextField), '42');
    await tap(t, 'Verificar');
    expect(
      find.textContaining('Escribe los seis dígitos del código'),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
    t.view.resetViewInsets();
    await launch(
      t,
      Accounts(const AccountProfile('id', 'Ana', 'ana_poli', 'b', 0, true)),
      Memory(),
      large: true,
    );
    await t.tap(find.widgetWithText(NavigationDestination, 'Perfil'));
    await t.pumpAndSettle();
    await tap(t, 'Preferencias');
    await t.scrollUntilVisible(
      find.text('Mis intereses'),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    await t.pumpAndSettle();
    await tap(t, 'Mis intereses');
    expect(find.text('Guardar intereses'), findsOneWidget);
    expect(
      Theme.of(t.element(find.text('Mis intereses'))).scaffoldBackgroundColor,
      warmBlack,
    );
    await t.scrollUntilVisible(
      find.text('Robótica'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    await t.pumpAndSettle();
    await tap(t, 'Robótica');
    expect(find.text('1 seleccionado'), findsOneWidget);
    await tap(t, 'Guardar intereses');
    expect(find.text('Mis intereses'), findsOneWidget);
    expect(find.text('Guardar intereses'), findsNothing);
    expect(t.takeException(), isNull);
  });

  for (final scale in [1.5, 1.8, 2.0]) {
    testWidgets('320 dp, texto $scale, teclado y movimiento reducido', (
      t,
    ) async {
      t.platformDispatcher.textScaleFactorTestValue = scale;
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      final repo = Accounts();
      final memory = Memory();
      await launch(t, repo, memory, large: true);
      await tap(t, 'Iniciar sesión');
      expect(find.text('@epn.edu.ec'), findsOneWidget);
      expect(find.text('Tu clave'), findsOneWidget);
      t.view.viewInsets = const FakeViewPadding(bottom: 250);
      await t.enterText(find.byType(TextFormField).first, 'incorrecto');
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      t.view.resetViewInsets();
      for (final profile in [
        empty,
        const AccountProfile('id', 'Luna', 'luna', null, null, false),
        academic,
      ]) {
        await launch(t, Accounts(profile), memory, large: true);
        expect(t.takeException(), isNull);
      }
      expect(t.getBottomRight(find.text('Continuar')).dy, lessThan(568));
      await tap(t, 'Omitir');
      await tap(t, 'Ir a Inicio');
      expect(t.takeException(), isNull);
    });
  }
}
