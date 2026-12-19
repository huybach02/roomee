import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/features/listing/data/listing_repository.dart';
import 'package:roomee/features/listing/presentation/screens/listing_preview_screen.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

const _workspace = ListingWorkspaceModel(
  id: 'ws-1',
  name: 'Nhà trọ Hoa Sen',
  address: '123 Test',
  contactName: 'Lan',
  contactPhone: '0901234567',
  contactZalo: '0901234567',
);

const _emptyDetail = ListingDetailModel(
  room: ListingDetailRoomModel(),
  workspace: ListingWorkspaceModel(id: 'ws-1', name: 'Nhà trọ Hoa Sen'),
);

ListingDetailModel _detail({DateTime? availableFrom}) => ListingDetailModel(
  title: 'Phòng đẹp',
  description: 'Gần chợ',
  rentPrice: 2800000,
  deposit: 1000000,
  availableFrom: availableFrom,
  minLeaseMonths: 6,
  genderPreference: ListingGenderPreference.female,
  images: const [
    ImageModel(path: 'a.jpg', url: 'https://x.test/a.jpg'),
    ImageModel(path: 'b.jpg', url: 'https://x.test/b.jpg'),
  ],
  room: const ListingDetailRoomModel(
    floor: 2,
    area: 25,
    maxOccupants: 3,
    customAmenities: ['Máy sấy'],
  ),
  serviceFees: const [
    ListingServiceFeeModel(
      name: 'Tiền điện',
      chargeType: ServiceFeeChargeType.byMeter,
      unit: 'kWh',
      price: 3500,
    ),
    ListingServiceFeeModel(name: 'Wifi'),
  ],
  workspace: _workspace,
);

class _FakeRepo implements IListingRepository {
  bool fail = false;

  @override
  Future<ListingModel> getListingById(String workspaceId, String id) async {
    if (fail) throw ServerException(message: 'Không tìm thấy tin');
    return ListingModel(
      id: id,
      workspaceId: workspaceId,
      room: const ListingRoomModel(id: 'r-1', code: 'P101'),
      detail: _detail(),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pump(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(400, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('vi'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('vi'), Locale('en')],
      home: screen,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(AppLocalizations.preload);

  testWidgets('hiện đủ nội dung, banner xem trước và nút liên hệ bị tắt', (
    tester,
  ) async {
    await _pump(
      tester,
      ListingPreviewScreen(workspaceId: 'ws-1', detail: _detail()),
    );

    for (final text in [
      t('listingPreviewNote'),
      '2.800.000 đ/tháng',
      'Phòng đẹp',
      'Gần chợ',
      '1.000.000 đ',
      '6 tháng',
      t('genderFemale'),
      'Máy sấy',
      '3.500 đ/kWh',
      'Nhà trọ Hoa Sen',
      '1/2',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.textContaining('25 m²', findRichText: true), findsOneWidget);
    // Phí 0đ: người thuê thấy "Liên hệ", không thấy "Chưa thiết lập giá".
    expect(find.text(t('listingContactForPrice')), findsOneWidget);
    expect(find.text(t('serviceFeeNoPrice')), findsNothing);

    for (final label in [t('listingCall'), 'Zalo', t('listingMessage')]) {
      final button = tester.widget<AppButton>(
        find.widgetWithText(AppButton, label),
      );
      expect(button.onPressed, isNull);
    }

    await tester.drag(find.byType(PageView), const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(find.text('2/2'), findsOneWidget);
  });

  testWidgets('field trống: ẩn mục không có dữ liệu', (tester) async {
    await _pump(
      tester,
      const ListingPreviewScreen(workspaceId: 'ws-1', detail: _emptyDetail),
    );

    expect(tester.takeException(), isNull);
    expect(find.text(t('listingUntitled')), findsOneWidget);
    expect(find.text(t('listingContactForPrice')), findsNWidgets(2));
    for (final key in [
      'roomAmenitiesTitle',
      'serviceFeeTitle',
      'fields.listingDescription',
      'listingMinLeaseLabel',
    ]) {
      expect(find.text(t(key)), findsNothing, reason: key);
    }
    expect(find.byType(PageView), findsNothing);
    expect(find.text('Zalo'), findsNothing);
  });

  testWidgets('nhãn ngày vào', (tester) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final future = today.add(const Duration(days: 10));

    for (final (date, label) in [
      (null, t('listingAvailableNow')),
      (today, t('listingAvailableNow')),
      (
        future,
        t('listingAvailableFromDate', {
          'date': FunctionHelper.formatDate(future),
        }),
      ),
    ]) {
      await _pump(
        tester,
        ListingPreviewScreen(
          key: UniqueKey(),
          workspaceId: 'ws-1',
          detail: _detail(availableFrom: date),
        ),
      );
      expect(find.textContaining(label, findRichText: true), findsOneWidget);
    }
  });

  testWidgets('mở bằng id: tải lỗi thì thử lại được', (tester) async {
    final repo = _FakeRepo()..fail = true;
    await _pump(
      tester,
      ListingPreviewScreen(
        workspaceId: 'ws-1',
        listingId: 'l-1',
        listingRepository: repo,
      ),
    );
    expect(find.text('Không tìm thấy tin'), findsOneWidget);

    repo.fail = false;
    await tester.tap(find.text(t('retry')));
    await tester.pumpAndSettle();
    expect(find.text('Phòng đẹp'), findsOneWidget);
  });
}
