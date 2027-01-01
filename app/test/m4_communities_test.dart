import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poligram/app/theme/poligram_theme.dart';
import 'package:poligram/features/communities/domain/repositories/community_repository.dart';
import 'package:poligram/features/communities/presentation/providers/communities.dart';
import 'package:poligram/features/communities/presentation/screens/community_detail_screen.dart';
import 'package:poligram/features/communities/presentation/screens/community_screen.dart';
import 'package:poligram/features/communities/presentation/screens/create_community_screen.dart';
import 'package:timezone/data/latest.dart' as tzdata;

class _FakeCommunities implements CommunityRepository {
  _FakeCommunities(this.items, this.membersByCommunity);

  final List<CommunityItem> items;
  final Map<String, List<CommunityMember>> membersByCommunity;
  final List<String> calls = [];

  @override
  Future<List<CommunitySummary>> listCommunities({CommunityKind? kind}) async =>
      [
        for (final item in items)
          if (kind == null || item.kind == kind)
            (
              id: item.id,
              name: item.name,
              kind: item.kind,
              viewerRole: item.viewerRole,
            ),
      ];

  @override
  Future<List<CommunityItem>> listDirectory({
    CommunityKind? kind,
    String query = '',
    bool onlyMine = false,
    int offset = 0,
    int limit = 20,
  }) async {
    calls.add('list:${kind?.name}:$query:$onlyMine:$offset');
    final filtered = items.where((item) {
      if (kind != null && item.kind != kind) return false;
      if (onlyMine && item.viewerRole == null) return false;
      if (query.isNotEmpty &&
          !item.name.toLowerCase().contains(query.toLowerCase())) {
        return false;
      }
      return true;
    }).toList();
    return filtered.skip(offset).take(limit).toList();
  }

  @override
  Future<CommunityDetails?> communityDetails(String communityId) async {
    final index = items.indexWhere((c) => c.id == communityId);
    if (index == -1) return null;
    final item = items[index];
    return CommunityDetails(
      community: item,
      createdAt: DateTime.utc(2026, 12, 1),
      ownerId: 'u1',
      ownerName: 'Ana Pérez',
    );
  }

  @override
  Future<List<CommunityMember>> listMembers(
    String communityId, {
    int offset = 0,
    int limit = 20,
  }) async => (membersByCommunity[communityId] ?? const [])
      .skip(offset)
      .take(limit)
      .toList();

  @override
  Future<String> createCommunity(CommunityDraft draft) async {
    calls.add('create:${draft.name}:${draft.kind.name}');
    return 'c-new';
  }

  @override
  Future<void> updateCommunity(
    String communityId, {
    required String name,
    required String description,
    required CommunityVisibility visibility,
  }) async {
    calls.add('update:$communityId:$name:${visibility.name}');
  }

  @override
  Future<void> joinCommunity(String communityId) async {
    calls.add('join:$communityId');
  }

  @override
  Future<void> leaveCommunity(String communityId) async {
    calls.add('leave:$communityId');
  }

  @override
  Future<void> changeRole(
    String communityId,
    String memberId,
    MembershipRole role,
  ) async {
    calls.add('role:$communityId:$memberId:${role.name}');
  }

  @override
  Future<List<CommunityEvent>> listEvents(
    String communityId, {
    DateTime? from,
  }) async => const [];

  @override
  Future<void> reserveEvent(String eventId) async {}

  @override
  Future<List<ListingSummary>> listMarketplace(String communityId) async =>
      const [];
}

Widget _wrap(
  Widget child,
  _FakeCommunities repo, {
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
  String viewerId = 'u2',
}) => ProviderScope(
  overrides: [
    communitiesRepository.overrideWithValue(repo),
    communityViewerId.overrideWithValue(viewerId),
  ],
  child: MaterialApp(
    theme: poligramTheme(brightness),
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(body: child),
    ),
  ),
);

void main() {
  setUpAll(() => tzdata.initializeTimeZones());

  const sports = (
    id: 'c1',
    slug: 'futbol-epn',
    name: 'Fútbol Politécnico',
    description: 'Partidos amistosos en las canchas del campus.',
    kind: CommunityKind.sports,
    visibility: CommunityVisibility.institution,
    viewerRole: null,
    memberCount: 18,
    upcomingEventsCount: 2,
    activeListingsCount: 0,
  );

  const reading = (
    id: 'c2',
    slug: 'lectura-epn',
    name: 'Club de Lectura',
    description: 'Ciencia ficción y ensayo cada jueves.',
    kind: CommunityKind.reading,
    visibility: CommunityVisibility.institution,
    viewerRole: MembershipRole.owner,
    memberCount: 9,
    upcomingEventsCount: 0,
    activeListingsCount: 0,
  );

  final members = {
    'c2': [
      (
        userId: 'u1',
        displayName: 'Ana Pérez',
        nickname: 'ana_p',
        avatarPath: null,
        role: MembershipRole.owner,
        joinedAt: DateTime.utc(2026, 12, 1),
      ),
      (
        userId: 'u2',
        displayName: 'Luis Mora',
        nickname: 'luis_m',
        avatarPath: null,
        role: MembershipRole.member,
        joinedAt: DateTime.utc(2026, 12, 2),
      ),
    ],
  };

  test('CommunityDraft valida nombre, caracteres y descripción', () {
    expect(
      const CommunityDraft(
        name: 'Club de Robótica',
        description: 'Proyectos con sensores',
        kind: CommunityKind.academic,
        visibility: CommunityVisibility.institution,
      ).error,
      isNull,
    );
    expect(
      const CommunityDraft(
        name: 'ab',
        description: '',
        kind: CommunityKind.sports,
        visibility: CommunityVisibility.institution,
      ).error,
      isNotNull,
    );
    expect(
      const CommunityDraft(
        name: '!!!',
        description: '',
        kind: CommunityKind.culture,
        visibility: CommunityVisibility.members,
      ).error,
      isNotNull,
    );
    expect(
      CommunityDraft(
        name: 'Lectura',
        description: 'a' * 501,
        kind: CommunityKind.reading,
        visibility: CommunityVisibility.institution,
      ).error,
      isNotNull,
    );
  });

  testWidgets('CommunityScreen filtra y se adapta a 320x568 con escala 2.0', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _FakeCommunities([sports, reading], members);
    await tester.pumpWidget(
      _wrap(
        const CommunityScreen(),
        repo,
        brightness: Brightness.dark,
        textScale: 2.0,
      ),
    );
    await tester.pumpAndSettle();

    final listScrollable = find.byType(Scrollable).first;

    await tester.scrollUntilVisible(
      find.text('Fútbol Politécnico'),
      200,
      scrollable: listScrollable,
    );
    expect(find.text('Fútbol Politécnico'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Club de Lectura'),
      200,
      scrollable: listScrollable,
    );
    expect(find.text('Club de Lectura'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final deportesChip = find.widgetWithText(FilterChip, 'Deportes');
    await tester.scrollUntilVisible(
      deportesChip,
      -200,
      scrollable: listScrollable,
    );
    await tester.ensureVisible(deportesChip);
    await tester.pumpAndSettle();
    await tester.tap(deportesChip);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Fútbol Politécnico'),
      200,
      scrollable: listScrollable,
    );
    expect(find.text('Fútbol Politécnico'), findsOneWidget);
    expect(find.text('Club de Lectura'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('CommunityDetailScreen permite unirse y muestra estado privado', (
    tester,
  ) async {
    final repo = _FakeCommunities([sports], const {});
    await tester.pumpWidget(_wrap(const CommunityDetailScreen('c1'), repo));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Unirme'));
    await tester.pumpAndSettle();
    expect(repo.calls, contains('join:c1'));

    await tester.pumpWidget(
      _wrap(const CommunityDetailScreen('missing'), repo),
    );
    await tester.pumpAndSettle();
    expect(find.text('Comunidad no disponible'), findsOneWidget);
  });

  testWidgets('CommunityDetailScreen deja al owner transferir rol', (
    tester,
  ) async {
    final repo = _FakeCommunities([reading], members);
    await tester.pumpWidget(
      _wrap(
        const CommunityDetailScreen('c2'),
        repo,
        viewerId: 'u1',
        brightness: Brightness.light,
        textScale: 1.5,
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.byTooltip('Cambiar rol'), 200);
    await tester.tap(find.byTooltip('Cambiar rol'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transferir administración'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Transferir'));
    await tester.pumpAndSettle();

    expect(repo.calls, contains('role:c2:u2:owner'));
  });

  testWidgets('CreateCommunityScreen valida antes de enviar', (tester) async {
    final repo = _FakeCommunities([sports], const {});
    await tester.pumpWidget(_wrap(const CreateCommunityScreen(), repo));
    await tester.pumpAndSettle();

    final submitButton = find.widgetWithText(FilledButton, 'Crear comunidad');
    await tester.scrollUntilVisible(
      submitButton,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(submitButton);
    await tester.pumpAndSettle();
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(
      find.text('Escribe un nombre de entre 3 y 80 caracteres.'),
      findsOneWidget,
    );
    expect(repo.calls, isEmpty);
  });
}
