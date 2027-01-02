import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poligram/core/media/gallery_image.dart';
import 'package:poligram/features/communities/domain/repositories/community_repository.dart';
import 'package:poligram/features/marketplace/domain/repositories/marketplace_repository.dart';
import 'package:poligram/features/marketplace/presentation/providers/marketplace.dart';
import 'package:poligram/features/marketplace/presentation/screens/listing_detail_screen.dart';
import 'package:poligram/features/marketplace/presentation/screens/marketplace_screen.dart';
import 'package:poligram/features/marketplace/presentation/screens/publish_listing_screen.dart';

class _FakeMarketplace implements MarketplaceRepository {
  List<MarketplaceListingItem> items = const [];
  MarketplaceListingDetail? detail;
  MarketplaceDraft? lastDraft;
  ListingStatus? lastStatus;
  MarketplaceFilter? lastFilter;

  @override
  Future<GalleryImage?> choosePhoto() async => null;

  @override
  Future<Uri> privatePhoto(String path) =>
      Future.value(Uri.parse('https://example.test/$path'));

  @override
  Future<List<MarketplaceListingItem>> listListings(
    MarketplaceFilter filter, {
    int offset = 0,
    int limit = 20,
  }) async {
    lastFilter = filter;
    return items;
  }

  @override
  Future<List<MarketplaceListingItem>> listMyListings({
    ListingStatus? status,
    int offset = 0,
    int limit = 20,
  }) async => items;

  @override
  Future<MarketplaceListingDetail?> findListing(String id) async => detail;

  @override
  Future<String> publish(MarketplaceDraft draft) async {
    lastDraft = draft;
    return 'new-id';
  }

  @override
  Future<void> updateListing(MarketplaceUpdateDraft draft) async {}

  @override
  Future<void> setStatus(String id, ListingStatus status) async {
    lastStatus = status;
  }
}

MarketplaceListingItem _sampleItem({String title = 'Calculadora científica'}) =>
    MarketplaceListingItem(
      id: 'item-1',
      communityId: 'comm-1',
      communityName: 'Mercado EPN',
      sellerId: 'seller-1',
      sellerName: 'Ana Pérez',
      sellerNickname: 'anaperez',
      title: title,
      description: 'Buen estado',
      priceCents: 1500,
      currency: 'USD',
      status: ListingStatus.available,
      createdAt: DateTime.utc(2026, 12, 31),
      mediaCount: 0,
      isSeller: false,
    );

MarketplaceListingDetail _sampleDetail({
  required bool isSeller,
  ListingStatus status = ListingStatus.available,
}) => MarketplaceListingDetail(
  id: 'item-1',
  communityId: 'comm-1',
  communityName: 'Mercado EPN',
  sellerId: 'seller-1',
  sellerName: 'Ana Pérez',
  sellerNickname: 'anaperez',
  title: 'Calculadora científica',
  description: 'Incluye tapa protectora.',
  priceCents: 1500,
  currency: 'USD',
  status: status,
  createdAt: DateTime.utc(2026, 12, 31),
  isSeller: isSeller,
  photoPaths: const [],
);

void main() {
  test('parsePriceToCents valida formatos decimales y límites', () {
    expect(parsePriceToCents('0'), 0);
    expect(parsePriceToCents('12.5'), 1250);
    expect(parsePriceToCents('12,50'), 1250);
    expect(parsePriceToCents('-1'), isNull);
    expect(parsePriceToCents('12.345'), isNull);
    expect(parsePriceToCents('100000.01'), isNull);
  });

  test('marketplacePrice muestra Gratis cuando el monto es 0', () {
    expect(marketplacePrice(0), 'Gratis');
    expect(marketplacePrice(1250), 'US\$ 12.50');
  });

  testWidgets(
    'MarketplaceScreen lista artículos y actualiza filtro de estado',
    (tester) async {
      final repo = _FakeMarketplace()..items = [_sampleItem()];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [marketplaceRepository.overrideWithValue(repo)],
          child: const MaterialApp(home: Scaffold(body: MarketplaceScreen())),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Calculadora científica'), findsOneWidget);
      expect(find.text('US\$ 15.00'), findsOneWidget);

      await tester.tap(find.text('Reservados'));
      await tester.pumpAndSettle();
      expect(repo.lastFilter?.status, MarketplaceStatusFilter.reserved);
    },
  );

  testWidgets('ListingDetailScreen muestra acciones de vendedor', (
    tester,
  ) async {
    final repo = _FakeMarketplace()..detail = _sampleDetail(isSeller: true);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [marketplaceRepository.overrideWithValue(repo)],
        child: const MaterialApp(
          home: Scaffold(body: ListingDetailScreen('item-1')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final editButton = find.text('Editar artículo');
    await tester.scrollUntilVisible(
      editButton,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(editButton, findsOneWidget);

    final reserveButton = find.text('Marcar reservado');
    await tester.scrollUntilVisible(
      reserveButton,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(reserveButton, findsOneWidget);
    await tester.tap(reserveButton);
    await tester.pumpAndSettle();
    expect(repo.lastStatus, ListingStatus.reserved);
  });

  testWidgets('ListingDetailScreen muestra vista de comprador', (tester) async {
    final buyerRepo = _FakeMarketplace()
      ..detail = _sampleDetail(isSeller: false);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [marketplaceRepository.overrideWithValue(buyerRepo)],
        child: const MaterialApp(
          home: Scaffold(body: ListingDetailScreen('item-1')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final sellerButton = find.text('Ver perfil del vendedor');
    await tester.scrollUntilVisible(
      sellerButton,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(sellerButton, findsOneWidget);
    expect(find.text('Editar artículo'), findsNothing);
  });

  testWidgets('PublishListingScreen valida campos antes de enviar', (
    tester,
  ) async {
    final repo = _FakeMarketplace();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          marketplaceRepository.overrideWithValue(repo),
          marketplaceCommunities.overrideWith(
            (_) async => const [(id: 'comm-1', name: 'Mercado EPN')],
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: PublishListingScreen())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Publicar artículo'));
    await tester.pumpAndSettle();
    expect(
      find.text('Selecciona una comunidad donde publicar.'),
      findsOneWidget,
    );
    expect(repo.lastDraft, isNull);
  });
}
