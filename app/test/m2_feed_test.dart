import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poligram/features/auth/presentation/providers/account.dart';
import 'package:poligram/features/feed/data/repositories/supabase_feed.dart';
import 'package:poligram/features/feed/domain/repositories/feed_repository.dart';
import 'package:poligram/features/feed/presentation/providers/feed.dart';
import 'package:poligram/features/feed/presentation/screens/feed_screen.dart';
import 'package:poligram/features/feed/presentation/screens/activity.dart';
import 'package:poligram/features/feed/presentation/screens/create_screen.dart';
import 'package:timezone/data/latest.dart' as tz;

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

void main() {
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
    await tester.tap(find.text('Apoyo'));
    await tester.pumpAndSettle();
    expect(repo.current.mine, Reaction.support);
    await tester.tap(find.byTooltip('Reaccionar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quitar reacción'));
    await tester.pumpAndSettle();
    expect(repo.current.mine, isNull);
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
