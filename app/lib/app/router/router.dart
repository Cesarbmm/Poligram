import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/communities/presentation/screens/edit_event_screen.dart';
import '../../features/communities/presentation/screens/my_events_screen.dart';
import '../../features/communities/presentation/screens/community_detail_screen.dart';
import '../../features/communities/presentation/screens/create_community_screen.dart';
import '../../features/marketplace/presentation/screens/edit_listing_screen.dart';
import '../../features/marketplace/presentation/screens/listing_detail_screen.dart';
import '../../features/marketplace/presentation/screens/marketplace_screen.dart';
import '../../features/marketplace/presentation/screens/my_listings_screen.dart';
import '../../features/marketplace/presentation/screens/publish_listing_screen.dart';
import '../../features/auth/domain/repositories/account_repository.dart';
import '../../features/auth/presentation/providers/account.dart';
import '../../features/auth/presentation/providers/preview.dart';
import '../../features/auth/presentation/screens/preview_screen.dart';
import '../../features/auth/presentation/widgets/entry_theme.dart';
import '../../features/auth/presentation/screens/access_screens.dart';
import '../../features/auth/presentation/screens/onboarding_screen.dart';
import '../../features/auth/presentation/screens/preferences_screen.dart';
import '../../features/auth/presentation/screens/verify_screen.dart';
import '../../features/auth/presentation/screens/welcome.dart';
import '../../features/communities/presentation/screens/community_screen.dart';
import '../../features/feed/presentation/screens/create_screen.dart';
import '../../features/feed/presentation/screens/event_screen.dart';
import '../../features/feed/presentation/screens/feed_screen.dart';
import '../../features/messaging/presentation/screens/messaging_screen.dart';
import '../../features/notifications/presentation/screens/notifications_screen.dart';
import '../../features/profile/presentation/screens/profile_edit_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/social/presentation/screens/connections_screen.dart';
import '../../features/social/presentation/screens/discovery.dart';
import '../../shared/widgets/ui.dart';

const _publicRoutes = {
  '/bienvenida',
  '/login',
  '/registro',
  '/verificar',
  '/recuperar',
};
const _setupRoutes = {
  AccountStage.identity: '/onboarding/identidad',
  AccountStage.academics: '/onboarding/estudios',
  AccountStage.interests: '/onboarding/intereses',
};

String? accountRedirect(
  String path,
  AccountStage? stage, {
  required bool recovery,
  bool pending = false,
  bool justCompleted = false,
}) {
  if (stage == null) return path == '/cargando' ? null : '/cargando';
  if (recovery && stage != AccountStage.signedOut) {
    return path == '/recuperar/clave' ? null : '/recuperar/clave';
  }
  if (stage == AccountStage.signedOut) {
    if (pending && path == '/cargando') return '/verificar';
    return _publicRoutes.contains(path) ? null : '/bienvenida';
  }
  if (stage == AccountStage.unavailable) {
    return path == '/cuenta' ? null : '/cuenta';
  }
  final setupRoute = _setupRoutes[stage];
  if (setupRoute != null) {
    final allowed = _setupRoutes.entries.any(
      (e) => e.value == path && e.key.index <= stage.index,
    );
    return allowed ? null : setupRoute;
  }
  if (justCompleted && path == '/onboarding/intereses') {
    return '/onboarding/listo';
  }
  if (justCompleted && path == '/onboarding/listo') return null;
  if (_publicRoutes.contains(path) ||
      path == '/cargando' ||
      path == '/cuenta' ||
      path.startsWith('/onboarding') ||
      path == '/recuperar/clave') {
    return '/inicio';
  }
  return null;
}

final router = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  // A profile edit must not reparse the route while the editor is popping.
  ref.listen(
    account.select(
      (state) => (state.hasError, state.value?.stage, state.value?.profile?.id),
    ),
    (_, _) => refresh.value++,
  );
  ref.listen(authJourney.select((s) => s.recovery), (_, _) => refresh.value++);
  final previewEnabled = kDebugMode && ref.watch(allowPreview);
  final result = GoRouter(
    initialLocation: '/cargando',
    refreshListenable: refresh,
    redirect: (context, state) {
      final path = state.uri.path;
      if (kDebugMode && path == '/desarrollo/componentes') return null;
      final snapshot = ref.read(account);
      if (snapshot.hasError) return path == '/cargando' ? null : '/cargando';
      if (kDebugMode &&
          previewEnabled &&
          path == '/desarrollo/vista-previa' &&
          snapshot.value?.stage == AccountStage.signedOut) {
        return null;
      }
      final journey = ref.read(authJourney);
      final id = snapshot.value?.profile?.id;
      return accountRedirect(
        path,
        snapshot.value?.stage,
        recovery: journey.recovery,
        pending: journey.pending,
        justCompleted: id != null && ref.read(finishing) == id,
      );
    },
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Página no disponible')),
      body: FeatureState(
        'No encontramos esta página',
        'Vuelve al inicio para continuar.',
        onRetry: () => context.go('/inicio'),
      ),
    ),
    routes: [
      _route('/cargando', const _AccountLoading()),
      if (kDebugMode && previewEnabled)
        _route('/desarrollo/vista-previa', const PreviewScreen()),
      _route('/cuenta', const _AccountUnavailable()),
      _route('/bienvenida', const WelcomeScreen()),
      _route('/login', const CredentialsScreen(EntryKind.signIn)),
      for (final (path, kind) in [
        ('/registro', EntryKind.register),
        ('/recuperar', EntryKind.recover),
      ])
        GoRoute(
          path: path,
          pageBuilder: (context, state) => _page(
            context,
            state,
            CredentialsScreen(kind, email: state.extra as String?),
          ),
        ),
      GoRoute(
        path: '/verificar',
        pageBuilder: (context, state) => _page(
          context,
          state,
          VerifyScreen(manual: state.extra as ManualCode?),
        ),
      ),
      _route('/onboarding/listo', const WelcomeScreen(complete: true)),
      _route(
        '/recuperar/clave',
        const CredentialsScreen(EntryKind.newPassword),
      ),
      _route(
        '/onboarding/identidad',
        const OnboardingScreen(OnboardingStep.identity),
      ),
      _route(
        '/onboarding/estudios',
        const OnboardingScreen(OnboardingStep.academics),
      ),
      _route(
        '/onboarding/intereses',
        const OnboardingScreen(OnboardingStep.interests),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, navigation) => _Shell(navigation),
        branches: [
          StatefulShellBranch(routes: [_route('/inicio', const FeedScreen())]),
          StatefulShellBranch(
            routes: [_route('/explorar', const DiscoveryScreen())],
          ),
          StatefulShellBranch(routes: [_route('/crear', const CreateScreen())]),
          StatefulShellBranch(
            routes: [_route('/comunidad', const CommunityScreen())],
          ),
          StatefulShellBranch(
            routes: [_route('/perfil', const ProfileScreen())],
          ),
        ],
      ),
      _route(
        '/perfil/editar',
        const _Detail('Editar perfil', ProfileEditScreen()),
      ),
      _route(
        '/amistades',
        const _Detail('Amistades y solicitudes', ConnectionsScreen()),
      ),
      _route('/mensajes', const _Detail('Mensajes', MessagingScreen())),
      _route('/mensajes/:id', const _Detail('Conversación', MessagingScreen())),
      _route(
        '/notificaciones',
        const _Detail('Notificaciones', NotificationsScreen()),
      ),
      _route(
        '/preferencias',
        const _Detail('Preferencias', PreferencesScreen()),
      ),
      _route(
        '/preferencias/intereses',
        const OnboardingScreen(OnboardingStep.interests, edit: true),
      ),
      GoRoute(
        path: '/personas/:id',
        pageBuilder: (context, state) => _page(
          context,
          state,
          _Detail('Perfil', PublicProfileScreen(state.pathParameters['id']!)),
        ),
      ),
      GoRoute(
        path: '/publicaciones/:id',
        pageBuilder: (context, state) => _page(
          context,
          state,
          _Detail('Publicación', PostDetailScreen(state.pathParameters['id']!)),
        ),
      ),
      _route(
        '/comunidades/nueva',
        const _Detail('Nueva comunidad', CreateCommunityScreen()),
      ),
      GoRoute(
        path: '/comunidades/:id',
        pageBuilder: (context, state) => _page(
          context,
          state,
          _Detail(
            'Comunidad',
            CommunityDetailScreen(state.pathParameters['id']!),
          ),
        ),
      ),
      _route('/mis-planes', const _Detail('Mis planes', MyEventsScreen())),
      GoRoute(
        path: '/eventos/:id/editar',
        pageBuilder: (context, state) => _page(
          context,
          state,
          _Detail(
            'Editar evento',
            EditEventScreen(state.pathParameters['id']!),
          ),
        ),
      ),
      _route(
        '/crear/evento',
        const _Detail('Crear evento', CreateEventScreen()),
      ),
      GoRoute(
        path: '/eventos/:id',
        pageBuilder: (context, state) => _page(
          context,
          state,
          _Detail('Evento', EventDetailScreen(state.pathParameters['id']!)),
        ),
      ),
      _route('/marketplace', const _Detail('Marketplace', MarketplaceScreen())),
      GoRoute(
        path: '/marketplace/nuevo',
        pageBuilder: (context, state) => _page(
          context,
          state,
          _Detail(
            'Publicar artículo',
            PublishListingScreen(
              initialCommunityId: state.uri.queryParameters['communityId'],
            ),
          ),
        ),
      ),
      _route(
        '/marketplace/mios',
        const _Detail('Mis publicaciones', MyListingsScreen()),
      ),
      GoRoute(
        path: '/marketplace/:id/editar',
        pageBuilder: (context, state) => _page(
          context,
          state,
          _Detail(
            'Editar artículo',
            EditListingScreen(state.pathParameters['id']!),
          ),
        ),
      ),
      GoRoute(
        path: '/marketplace/:id',
        pageBuilder: (context, state) => _page(
          context,
          state,
          _Detail('Artículo', ListingDetailScreen(state.pathParameters['id']!)),
        ),
      ),
      if (kDebugMode)
        _route(
          '/desarrollo/componentes',
          const _Detail('Componentes', _ComponentCatalog()),
        ),
    ],
  );
  ref.onDispose(() {
    result.dispose();
    refresh.dispose();
  });
  return result;
});

GoRoute _route(String path, Widget screen) => GoRoute(
  path: path,
  pageBuilder: (context, state) => _page(context, state, screen),
);

Page<void> _page(BuildContext context, GoRouterState state, Widget screen) {
  final path = state.uri.path;
  if (_publicRoutes.contains(path) ||
      path.startsWith('/onboarding') ||
      path == '/recuperar/clave' ||
      path == '/cargando' ||
      (kDebugMode && path == '/desarrollo/vista-previa')) {
    screen = EntryTheme(child: screen);
  }
  final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
  if (reduce) return NoTransitionPage(key: state.pageKey, child: screen);
  if (_publicRoutes.contains(state.uri.path) ||
      state.uri.path.startsWith('/onboarding') ||
      state.uri.path == '/recuperar/clave') {
    return CustomTransitionPage<void>(
      key: state.pageKey,
      child: screen,
      transitionDuration: const Duration(milliseconds: 315),
      reverseTransitionDuration: const Duration(milliseconds: 170),
      transitionsBuilder: (_, animation, _, child) {
        final curved = animation.drive(CurveTween(curve: Curves.easeOutCubic));
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(.055, 0),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }
  return MaterialPage(key: state.pageKey, child: screen);
}

class _Detail extends StatelessWidget {
  const _Detail(this.title, this.child);
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SafeArea(child: child),
  );
}

class _Shell extends StatelessWidget {
  const _Shell(this.navigation);
  final StatefulNavigationShell navigation;

  @override
  Widget build(BuildContext context) {
    final index = navigation.currentIndex;
    const labels = ['Inicio', 'Explorar', 'Crear', 'Comunidad', 'Perfil'];
    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && index != 0) navigation.goBranch(0);
      },
      child: Scaffold(
        appBar: AppBar(
          title: index == 0 ? const Brand(width: 116) : Text(labels[index]),
          actions: [
            if (index == 0) ...[
              IconButton(
                tooltip: 'Mensajes',
                icon: const Icon(Icons.chat_bubble_outline),
                onPressed: () => context.push('/mensajes'),
              ),
              IconButton(
                tooltip: 'Notificaciones',
                icon: const Icon(Icons.notifications_outlined),
                onPressed: () => context.push('/notificaciones'),
              ),
            ],
            if (index == 4)
              IconButton(
                tooltip: 'Preferencias',
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => context.push('/preferencias'),
              ),
          ],
        ),
        body: SafeArea(bottom: false, child: navigation),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          labelBehavior: MediaQuery.textScalerOf(context).scale(10) > 15
              ? NavigationDestinationLabelBehavior.onlyShowSelected
              : NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: (next) =>
              navigation.goBranch(next, initialLocation: next == index),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Inicio',
            ),
            NavigationDestination(icon: Icon(Icons.search), label: 'Explorar'),
            NavigationDestination(
              icon: Icon(Icons.add_box_outlined),
              selectedIcon: Icon(Icons.add_box),
              label: 'Crear',
            ),
            NavigationDestination(
              icon: Icon(Icons.groups_outlined),
              selectedIcon: Icon(Icons.groups),
              label: 'Comunidad',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Perfil',
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountLoading extends ConsumerWidget {
  const _AccountLoading();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: ref.watch(account).hasError
        ? FeatureState(
            'No pudimos cargar tu sesión',
            'Verifica la conexión con Poligram.',
            onRetry: () => ref.invalidate(account),
          )
        : const Center(child: AnimatedBrand()),
  );
}

class _AccountUnavailable extends ConsumerWidget {
  const _AccountUnavailable();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const FeatureState(
          'Cuenta no disponible',
          'Revisa el estado de tu cuenta o vuelve a iniciar sesión.',
        ),
        TextButton(
          onPressed: () async {
            try {
              await ref.read(account.notifier).signOut();
            } catch (_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'No se pudo cerrar la sesión. Inténtalo de nuevo.',
                    ),
                  ),
                );
              }
            }
          },
          child: const Text('Cerrar sesión'),
        ),
      ],
    ),
  );
}

class _ComponentCatalog extends StatelessWidget {
  const _ComponentCatalog();

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const Brand(),
      const TextField(decoration: InputDecoration(labelText: 'Campo de texto')),
      FilledButton(onPressed: () {}, child: const Text('Botón principal')),
      OutlinedButton(onPressed: () {}, child: const Text('Botón secundario')),
      const Card(
        child: ListTile(
          title: Text('Tarjeta'),
          leading: StudentAvatar('Estudiante'),
        ),
      ),
      const Wrap(
        children: [
          Chip(label: Text('Etiqueta')),
          FilterChip(
            label: Text('Seleccionado'),
            selected: true,
            onSelected: null,
          ),
        ],
      ),
      const InlineError('Mensaje de error'),
      const FeatureState('Estado vacío', 'Descripción del estado.'),
      const LinearProgressIndicator(),
    ],
  );
}
