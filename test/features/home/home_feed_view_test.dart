import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/features/home/data/home_listing_repository.dart';
import 'package:roomee/features/home/data/models/home_listing_model.dart';
import 'package:roomee/features/home/presentation/widgets/home_feed_view.dart';
import 'package:roomee/features/home/presentation/widgets/home_listing_card.dart';

class _FakeHomeRepo implements IHomeListingRepository {
  List<HomeListingModel> items;
  Object? error;

  _FakeHomeRepo(this.items);

  @override
  Future<PaginationModel<HomeListingModel>> getFeedListings({
    Map<String, dynamic>? queryParameters,
  }) async {
    if (error != null) throw error!;
    return PaginationModel(
      data: items,
      total: items.length,
      page: 1,
      limit: 20,
      totalPages: 1,
    );
  }

  @override
  Future<ListingDetailModel> getFeedListingDetail(String id) =>
      throw UnimplementedError();
}

HomeListingModel _item(String id) => HomeListingModel(
  id: id,
  title: 'Tin đăng $id',
  rentPrice: 2500000,
  maxOccupants: 2,
  availableFrom: DateTime.now(),
);

Widget _app(Widget child) => MaterialApp(
  locale: const Locale('vi'),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  setUp(() async {
    await AppLocalizations.preload();
  });

  testWidgets('toggle Dọc/Ngang và persist home_listing_view_mode', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'home_listing_view_mode': 'horizontal',
    });
    final repo = _FakeHomeRepo([_item('a'), _item('b')]);

    await tester.pumpWidget(_app(HomeFeedView(repository: repo)));
    await tester.pumpAndSettle();

    var cards = tester
        .widgetList<HomeListingCard>(find.byType(HomeListingCard))
        .toList();
    expect(cards.length, 2);
    expect(
      cards.every((c) => c.viewMode == ListingViewMode.horizontal),
      isTrue,
    );

    await tester.tap(find.byKey(const ValueKey('home-view-mode-vertical')));
    await tester.pumpAndSettle();
    cards = tester
        .widgetList<HomeListingCard>(find.byType(HomeListingCard))
        .toList();
    expect(cards.every((c) => c.viewMode == ListingViewMode.vertical), isTrue);
    expect(
      await const FlutterSecureStorage().read(key: 'home_listing_view_mode'),
      'vertical',
    );

    // Mở lại màn hình mới vẫn giữ chế độ đã chọn
    await tester.pumpWidget(
      _app(HomeFeedView(key: UniqueKey(), repository: repo)),
    );
    await tester.pumpAndSettle();
    cards = tester
        .widgetList<HomeListingCard>(find.byType(HomeListingCard))
        .toList();
    expect(cards.every((c) => c.viewMode == ListingViewMode.vertical), isTrue);
  });

  testWidgets('hiển thị empty state và error state, bấm Thử lại tải được', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final emptyRepo = _FakeHomeRepo([]);
    await tester.pumpWidget(_app(HomeFeedView(repository: emptyRepo)));
    await tester.pumpAndSettle();

    expect(find.text(t('homeEmptyTitle')), findsOneWidget);
    expect(find.text(t('homeEmptySubtitle')), findsOneWidget);
    expect(find.text(t('homeClearFilters')), findsNothing);

    final errorRepo = _FakeHomeRepo([_item('x')])..error = Exception('network');
    await tester.pumpWidget(
      _app(HomeFeedView(key: UniqueKey(), repository: errorRepo)),
    );
    await tester.pumpAndSettle();
    expect(find.text(t('listingLoadError')), findsOneWidget);
    expect(find.text(t('retry')), findsOneWidget);

    errorRepo.error = null;
    await tester.tap(find.text(t('retry')));
    await tester.pumpAndSettle();
    expect(find.byType(HomeListingCard), findsOneWidget);
    expect(find.text('Tin đăng x'), findsOneWidget);
  });
}
