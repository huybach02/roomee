import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/features/home/data/home_listing_repository.dart';
import 'package:roomee/features/home/data/models/home_listing_model.dart';
import 'package:roomee/features/home/presentation/screens/home_listing_detail_screen.dart';
import 'package:roomee/features/listing/presentation/widgets/listing_detail_view.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:url_launcher/url_launcher.dart';

ListingDetailModel _detail() => const ListingDetailModel(
  title: 'Phòng đẹp gần chợ',
  description: 'Thoáng mát',
  rentPrice: 2800000,
  deposit: 1000000,
  minLeaseMonths: 6,
  genderPreference: ListingGenderPreference.female,
  room: ListingDetailRoomModel(
    floor: 2,
    area: 25,
    maxOccupants: 3,
    customAmenities: ['Máy sấy'],
  ),
  serviceFees: [
    ListingServiceFeeModel(
      name: 'Tiền điện',
      chargeType: ServiceFeeChargeType.byMeter,
      unit: 'kWh',
      price: 3500,
    ),
  ],
  workspace: ListingWorkspaceModel(
    id: 'ws-1',
    name: 'Nhà trọ Hoa Sen',
    address: '123 Test',
    contactName: 'Lan',
    contactPhone: '0901234567',
    contactZalo: '090 123 4567',
  ),
);

class _FakeHomeDetailRepo implements IHomeListingRepository {
  bool fail = false;

  @override
  Future<ListingDetailModel> getFeedListingDetail(String id) async {
    if (fail) throw ServerException(message: 'Không tìm thấy tin đăng');
    return _detail();
  }

  @override
  Future<PaginationModel<HomeListingModel>> getFeedListings({
    Map<String, dynamic>? queryParameters,
  }) => throw UnimplementedError();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pump(WidgetTester tester, HomeListingDetailScreen screen) async {
  tester.view.physicalSize = const Size(400, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp.router(
      locale: const Locale('vi'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('vi'), Locale('en')],
      routerConfig: GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => screen),
          GoRoute(
            path: AppRoutes.conversation,
            builder: (_, state) => Text('chat ${state.extra}'),
          ),
        ],
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(AppLocalizations.preload);

  testWidgets('hiển thị chi tiết và mở đúng tel/Zalo', (tester) async {
    final calls = <({Uri uri, LaunchMode? mode})>[];
    await _pump(
      tester,
      HomeListingDetailScreen(
        listingId: 'l-1',
        repository: _FakeHomeDetailRepo(),
        urlLauncher: (uri, {mode}) async {
          calls.add((uri: uri, mode: mode));
          return true;
        },
      ),
    );

    expect(find.byType(ListingDetailView), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Phòng đẹp gần chợ'),
      ),
      findsOneWidget,
    );
    expect(find.text('Nhà trọ Hoa Sen'), findsOneWidget);
    expect(find.text(t('listingPostedBy')), findsNothing);

    await tester.tap(find.widgetWithText(AppButton, t('listingCall')));
    await tester.pump();
    expect(calls.last.uri.toString(), 'tel:0901234567');
    expect(calls.last.mode, LaunchMode.platformDefault);

    await tester.tap(find.widgetWithText(AppButton, 'Zalo'));
    await tester.pump();
    expect(calls.last.uri.toString(), 'https://zalo.me/0901234567');
    expect(calls.last.mode, LaunchMode.externalApplication);

    await tester.tap(find.widgetWithText(AppButton, t('listingMessage')));
    await tester.pumpAndSettle();
    expect(find.text('chat {listingId: l-1}'), findsOneWidget);
  });

  testWidgets('mở ứng dụng thất bại hiển thị thông báo lỗi', (tester) async {
    await _pump(
      tester,
      HomeListingDetailScreen(
        listingId: 'l-1',
        repository: _FakeHomeDetailRepo(),
        urlLauncher: (uri, {mode}) async => false,
      ),
    );

    await tester.tap(find.widgetWithText(AppButton, t('listingCall')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(t('homeLaunchPhoneError')), findsOneWidget);

    await tester.tap(find.widgetWithText(AppButton, 'Zalo'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(t('homeLaunchZaloError')), findsOneWidget);
  });

  testWidgets('tải chi tiết lỗi có thể thử lại', (tester) async {
    final repo = _FakeHomeDetailRepo()..fail = true;
    await _pump(
      tester,
      HomeListingDetailScreen(listingId: 'l-1', repository: repo),
    );
    expect(find.text('Không tìm thấy tin đăng'), findsOneWidget);

    repo.fail = false;
    await tester.tap(find.text(t('retry')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Phòng đẹp gần chợ'),
      ),
      findsOneWidget,
    );
  });
}
