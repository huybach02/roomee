import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/features/home/data/models/home_listing_model.dart';
import 'package:roomee/features/home/presentation/widgets/home_listing_card.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

HomeListingModel _item({
  int rentPrice = 3500000,
  DateTime? availableFrom,
  ListingGenderPreference genderPreference = ListingGenderPreference.female,
  DateTime? pushedAt,
  int imageCount = 6,
}) {
  return HomeListingModel(
    id: 'l-1',
    title: 'Phòng ban công thoáng mát gần ĐH',
    rentPrice: rentPrice,
    availableFrom: availableFrom,
    genderPreference: genderPreference,
    pushedAt: pushedAt ?? DateTime.now().subtract(const Duration(hours: 2)),
    imageCount: imageCount,
    area: 25,
    maxOccupants: 2,
    workspaceType: WorkspaceType.rentedRoom,
    province: const ProvinceModel(
      id: 2,
      code: 79,
      fullName: 'TP. Thủ Đức',
      codeName: 'thu_duc',
    ),
    ward: const WardModel(
      id: 12,
      code: 7,
      provinceId: 2,
      fullName: 'P. Linh Trung',
      codeName: 'linh_trung',
    ),
  );
}

Future<void> _pump(
  WidgetTester tester,
  HomeListingModel item,
  ListingViewMode viewMode, {
  Size size = const Size(400, 900),
}) async {
  tester.view.physicalSize = size;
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
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(8),
          child: HomeListingCard(item: item, viewMode: viewMode),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(AppLocalizations.preload);

  testWidgets('thẻ dọc hiển thị đủ thông tin và placeholder ảnh', (
    tester,
  ) async {
    await _pump(tester, _item(), ListingViewMode.vertical);

    expect(find.text('3.500.000 đ/tháng'), findsOneWidget);
    expect(find.text('Phòng ban công thoáng mát gần ĐH'), findsOneWidget);
    expect(find.text('25 m² · 2 người'), findsOneWidget);
    expect(find.text('P. Linh Trung, TP. Thủ Đức'), findsOneWidget);
    expect(find.text(t('listingAvailableNow')), findsOneWidget);
    expect(find.text(t('homeWorkspaceTypeRentedRoom')), findsOneWidget);
    expect(find.text(t('genderFemale')), findsOneWidget);
    expect(find.text('1/6'), findsOneWidget);
    expect(find.text(t('timeAgoHours', {'count': '2'})), findsOneWidget);
    expect(find.byIcon(Icons.image_outlined), findsOneWidget);
  });

  testWidgets(
    'thẻ ngang hiển thị meta gộp 1 dòng và badge ngày không xuống dòng',
    (tester) async {
      final future = DateUtils.dateOnly(
        DateTime.now().add(const Duration(days: 5)),
      );
      await _pump(
        tester,
        _item(
          availableFrom: future,
          pushedAt: DateTime.now().subtract(const Duration(days: 2)),
        ),
        ListingViewMode.horizontal,
        size: const Size(360, 900),
      );

      expect(find.text('25 m² · 2 người · P. Linh Trung'), findsOneWidget);
      expect(find.text('1/6'), findsOneWidget);
      expect(find.text(t('genderFemale')), findsOneWidget);
      expect(find.text(t('timeAgoDays', {'count': '2'})), findsOneWidget);
      final dateLabel = t('listingAvailableFromDate', {
        'date': FunctionHelper.formatDate(future),
      });
      final badgeText = find.text(dateLabel);
      expect(badgeText, findsOneWidget);
      expect(tester.getSize(badgeText).height, lessThan(30));
    },
  );

  testWidgets(
    'giá 0 hiển thị Liên hệ, dọn vào ngay dùng nhãn ngắn ở thẻ ngang',
    (tester) async {
      await _pump(
        tester,
        _item(
          rentPrice: 0,
          availableFrom: null,
          genderPreference: ListingGenderPreference.any,
        ),
        ListingViewMode.horizontal,
      );

      expect(find.text(t('listingContactForPrice')), findsOneWidget);
      expect(find.text(t('homeAvailableNowShort')), findsOneWidget);
      expect(find.text(t('genderFemale')), findsNothing);
    },
  );
}
